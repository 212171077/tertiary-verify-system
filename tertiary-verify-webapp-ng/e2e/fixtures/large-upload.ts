import type { Page } from '@playwright/test';

/** Deterministic, photo-sized PNG generated from synthetic pixels (no personal images). */
export async function largeUploadPng(page: Page): Promise<Buffer> {
  const dataUrl = await page.evaluate(() => {
    const canvas = document.createElement('canvas');
    canvas.width = 1280;
    canvas.height = 960;
    const context = canvas.getContext('2d')!;
    const pixels = context.createImageData(canvas.width, canvas.height);
    let state = 123456789;
    for (let i = 0; i < pixels.data.length; i += 4) {
      state ^= state << 13;
      state ^= state >>> 17;
      state ^= state << 5;
      pixels.data[i] = state & 255;
      pixels.data[i + 1] = (state >>> 8) & 255;
      pixels.data[i + 2] = (state >>> 16) & 255;
      pixels.data[i + 3] = 255;
    }
    context.putImageData(pixels, 0, 0);
    return canvas.toDataURL('image/png');
  });
  return Buffer.from(dataUrl.split(',')[1], 'base64');
}
