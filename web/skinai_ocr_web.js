// SkinAI On-Device Web OCR Bridge (Tesseract.js WASM)
// Reads front brand names OR back INCI ingredient lists directly inside
// iPhone Safari, Android Chrome, and Desktop browsers with zero cloud upload.
(function () {
  let workerPromise = null;

  async function getWorker() {
    if (!window.Tesseract) {
      throw new Error('Web OCR engine is still loading. Check internet connection and retry.');
    }
    if (!workerPromise) {
      workerPromise = window.Tesseract.createWorker('eng');
    }
    return await workerPromise;
  }

  function loadAndPreprocess(dataUrl) {
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => {
        // Upscale small labels / cap huge camera shots to ~1400px for sharp OCR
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
        resolve(canvas);
      };
      img.onerror = () => reject(new Error('Unable to decode bottle photo in browser.'));
      img.src = dataUrl;
    });
  }

  window.skinaiRunOcrWeb = async function (dataUrl) {
    try {
      const canvas = await loadAndPreprocess(dataUrl);
      const worker = await getWorker();
      const result = await worker.recognize(canvas);
      const text = (result && result.data && result.data.text) ? result.data.text.trim() : '';
      const confidence = (result && result.data && typeof result.data.confidence === 'number')
        ? result.data.confidence
        : 0;
      return JSON.stringify({
        text: text,
        confidence: confidence,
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
