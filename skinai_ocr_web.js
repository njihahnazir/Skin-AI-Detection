// Skin Atelier On-Device Web OCR Bridge (Tesseract.js WASM)
// Reads front brand names OR back INCI ingredient lists directly inside
// iPhone Safari, Android Chrome, and Desktop browsers with zero cloud upload.
(function () {
  let workerPromise = null;

  async function getWorker() {
    if (!window.Tesseract) {
      throw new Error('Web OCR engine is still loading. Check internet connection and retry.');
    }
    if (!workerPromise) {
      workerPromise = window.Tesseract.createWorker('eng').catch(err => {
        // Reset cached worker promise on transient network failure so retry works
        workerPromise = null;
        throw err;
      });
    }
    return await workerPromise;
  }

  function loadAndPreprocess(dataUrl) {
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => {
        // 1. Fast native 80x80 brightness/glare/contrast check (<10ms even on 12MP phone photos)
        const qCanvas = document.createElement('canvas');
        qCanvas.width = 80;
        qCanvas.height = 80;
        const qCtx = qCanvas.getContext('2d', { willReadFrequently: true });
        qCtx.drawImage(img, 0, 0, 80, 80);
        const qData = qCtx.getImageData(0, 0, 80, 80).data;
        let sum = 0;
        let sumSq = 0;
        let brightCount = 0;
        const total = 80 * 80;
        for (let i = 0; i < total; i++) {
          const lum = 0.299 * qData[i * 4] + 0.587 * qData[i * 4 + 1] + 0.114 * qData[i * 4 + 2];
          sum += lum;
          sumSq += lum * lum;
          if (lum > 242) brightCount++;
        }
        const mean = sum / total;
        const variance = Math.max(0, (sumSq / total) - (mean * mean));
        const glareRatio = brightCount / total;
        const quality = {
          isTooDark: mean < 44,
          isOverexposed: mean > 234 || glareRatio > 0.58,
          isLowContrast: variance < 180,
        };

        // 2. Cap huge camera shots to ~1400px for fast, sharp OCR
        const maxDim = 1400;
        let w = img.naturalWidth || img.width;
        let h = img.naturalHeight || img.height;
        if (w > maxDim || h > maxDim) {
          const scale = maxDim / Math.max(w, h);
          w = Math.round(w * scale);
          h = Math.round(h * scale);
        }
        const canvas = document.createElement('canvas');
        canvas.width = w;
        canvas.height = h;
        const ctx = canvas.getContext('2d', { willReadFrequently: true });
        ctx.drawImage(img, 0, 0, w, h);

        // Mild grayscale + contrast boost improves small INCI print readability
        const imgData = ctx.getImageData(0, 0, w, h);
        const d = imgData.data;
        for (let i = 0; i < d.length; i += 4) {
          const gray = 0.299 * d[i] + 0.587 * d[i + 1] + 0.114 * d[i + 2];
          const boosted = Math.max(0, Math.min(255, (gray - 128) * 1.25 + 128));
          d[i] = d[i + 1] = d[i + 2] = boosted;
        }
        ctx.putImageData(imgData, 0, 0);
        resolve({ canvas, quality });
      };
      img.onerror = () => reject(new Error('Unable to decode bottle photo in browser. Please use a JPG or PNG image.'));
      img.src = dataUrl;
    });
  }

  window.skinaiRunOcrWeb = async function (dataUrl) {
    try {
      const { canvas, quality } = await loadAndPreprocess(dataUrl);
      const worker = await getWorker();
      const result = await worker.recognize(canvas);
      const text = (result && result.data && result.data.text) ? result.data.text.trim() : '';
      const confidence = (result && result.data && typeof result.data.confidence === 'number')
        ? result.data.confidence
        : 0;
      return JSON.stringify({
        text: text,
        confidence: confidence,
        quality: quality,
      });
    } catch (err) {
      return JSON.stringify({
        text: '',
        confidence: 0,
        error: (err && err.message) ? err.message : String(err),
      });
    }
  };
})();
