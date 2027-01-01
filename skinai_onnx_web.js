// Skin Atelier ONNX Runtime Web Bridge (100% On-Device Browser Inference)
// Runs the exact same PyTorch->ONNX CNN (skinai_skin_type_v2.onnx) on iPhone,
// iPad, Android, Mac, and Windows browsers with zero cloud image upload.
(function () {
  const CLASS_NAMES = ['Combination', 'Dry', 'Normal', 'Oily'];
  const MEAN = [0.485, 0.456, 0.406];
  const STD = [0.229, 0.224, 0.225];
  let sessionPromise = null;
  let concernsSessionPromise = null;
  let concernsUnavailable = false;

  async function getConcernsSession() {
    if (concernsUnavailable || !window.ort) return null;
    if (!concernsSessionPromise) {
      const url = 'assets/assets/models/skinai_skin_concerns_v1.onnx';
      concernsSessionPromise = fetch(url, { method: 'HEAD' })
        .then(r => {
          if (!r.ok) {
            concernsUnavailable = true;
            return null;
          }
          return window.ort.InferenceSession.create(url, {
            executionProviders: ['wasm'],
          });
        })
        .catch(() => {
          concernsUnavailable = true;
          return null;
        });
    }
    return await concernsSessionPromise;
  }

  async function getSession() {
    if (!window.ort) {
      throw new Error('ONNX Runtime Web is still loading. Please check internet connection and retry.');
    }
    if (!sessionPromise) {
      // Serve WASM runtime files from jsDelivr CDN matching version 1.20.1
      window.ort.env.wasm.wasmPaths = 'https://cdn.jsdelivr.net/npm/onnxruntime-web@1.20.1/dist/';
      window.ort.env.wasm.numThreads = 1;
      const modelUrl = 'assets/assets/models/skinai_skin_type_v2.onnx';
      sessionPromise = window.ort.InferenceSession.create(modelUrl, {
        executionProviders: ['wasm'],
      }).catch(err => {
        // Reset cached promise on transient network error so retry succeeds without reload
        sessionPromise = null;
        throw err;
      });
    }
    return await sessionPromise;
  }

  function loadImage(dataUrl) {
    return new Promise((resolve, reject) => {
      const img = new Image();
      img.onload = () => resolve(img);
      img.onerror = () => reject(new Error('Unable to decode face image in browser. Please upload a JPG or PNG photo.'));
      img.src = dataUrl;
    });
  }

  window.skinaiRunOnnxWeb = async function (dataUrl) {
    try {
      const img = await loadImage(dataUrl);
      // Center-square face ROI crop into 224x224 canvas (fast native GPU resize even for 12MP phone photos)
      const size = Math.min(img.naturalWidth || img.width, img.naturalHeight || img.height);
      const sx = Math.max(0, Math.floor(((img.naturalWidth || img.width) - size) / 2));
      const sy = Math.max(0, Math.floor(((img.naturalHeight || img.height) - size) / 2.4));

      const canvas = document.createElement('canvas');
      canvas.width = 224;
      canvas.height = 224;
      const ctx = canvas.getContext('2d', { willReadFrequently: true });
      ctx.drawImage(img, sx, sy, size, size, 0, 0, 224, 224);

      const imageData = ctx.getImageData(0, 0, 224, 224).data;
      const planeSize = 224 * 224;
      const floatData = new Float32Array(3 * planeSize);

      for (let i = 0; i < planeSize; i++) {
        const r = imageData[i * 4] / 255.0;
        const g = imageData[i * 4 + 1] / 255.0;
        const b = imageData[i * 4 + 2] / 255.0;
        floatData[i] = (r - MEAN[0]) / STD[0];
        floatData[planeSize + i] = (g - MEAN[1]) / STD[1];
        floatData[2 * planeSize + i] = (b - MEAN[2]) / STD[2];
      }

      const session = await getSession();
      const inputTensor = new window.ort.Tensor('float32', floatData, [1, 3, 224, 224]);
      const outputs = await session.run({ input: inputTensor });
      const probTensor = outputs['probabilities'] || Object.values(outputs)[0];
      const raw = Array.from(probTensor.data);

      let bestIdx = 0;
      for (let i = 1; i < raw.length; i++) {
        if (raw[i] > raw[bestIdx]) bestIdx = i;
      }

      const probabilities = {};
      for (let i = 0; i < CLASS_NAMES.length; i++) {
        probabilities[CLASS_NAMES[i]] = Number((raw[i] * 100).toFixed(2));
      }

      const previewDataUrl = canvas.toDataURL('image/jpeg', 0.85);

      // Optional 2nd trained CNN model for Acne / Redness / Dark Spots
      let concernsCues = null;
      try {
        const cSession = await getConcernsSession();
        if (cSession) {
          const cOut = await cSession.run({ input: inputTensor });
          const cTensor = cOut['probabilities'] || Object.values(cOut)[0];
          const cRaw = Array.from(cTensor.data);
          if (cRaw.length >= 4) {
            concernsCues = {
              blemishScore: Math.round(cRaw[1] * 100),
              rednessScore: Math.round(cRaw[2] * 100),
              darkSpotScore: Math.round(cRaw[3] * 100),
              isTrainedModel: true,
            };
          }
        }
      } catch (_) {}

      return JSON.stringify({
        skinType: CLASS_NAMES[bestIdx],
        confidence: Number((raw[bestIdx] * 100).toFixed(2)),
        probabilities: probabilities,
        previewDataUrl: previewDataUrl,
        concernsCues: concernsCues,
      });
    } catch (err) {
      return JSON.stringify({
        error: (err && err.message) ? err.message : String(err),
      });
    }
  };
})();
