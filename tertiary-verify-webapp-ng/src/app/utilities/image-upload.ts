import { HttpErrorResponse } from '@angular/common/http';

const SMALL_IMAGE_BYTES = 128 * 1024;
const MAX_ENCODED_BYTES = 256 * 1024;
const MAX_DIMENSION = 512;

export interface PreparedImage {
  image: string;
  contentType: string;
  dataUrl: string;
}

function readDataUrl(file: Blob): Promise<string> {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => typeof reader.result === 'string' ? resolve(reader.result) : reject(new Error('Invalid image'));
    reader.onerror = reader.onabort = () => reject(new Error('Image could not be read'));
    reader.readAsDataURL(file);
  });
}

function toPayload(dataUrl: string, contentType: string): PreparedImage {
  const prefix = 'data:' + contentType + ';base64,';
  if (!dataUrl.startsWith(prefix) || dataUrl.length <= prefix.length) throw new Error('Invalid image');
  const image = dataUrl.slice(prefix.length);
  if (image.length > MAX_ENCODED_BYTES) throw new Error('Image could not be compressed');
  return { image, contentType, dataUrl };
}

/**
 * Keep the existing small-file format, but resize large photos before Base64
 * encoding. The server also validates and normalizes images independently.
 */
export async function prepareImageUpload(file: File): Promise<PreparedImage> {
  if (file.size <= SMALL_IMAGE_BYTES) {
    return toPayload(await readDataUrl(file), file.type);
  }

  const url = URL.createObjectURL(file);
  try {
    const decoded = await new Promise<HTMLImageElement>((resolve, reject) => {
      const image = new Image();
      image.onload = () => resolve(image);
      image.onerror = () => reject(new Error('Invalid image'));
      image.src = url;
    });
    if (!decoded.naturalWidth || !decoded.naturalHeight) throw new Error('Invalid image');

    const canvas = document.createElement('canvas');
    // Bounded dimensions keep JPEG transport well below common proxy body limits.
    for (const maxDimension of [MAX_DIMENSION, 384, 256]) {
      const scale = Math.min(1, maxDimension / Math.max(decoded.naturalWidth, decoded.naturalHeight));
      canvas.width = Math.max(1, Math.round(decoded.naturalWidth * scale));
      canvas.height = Math.max(1, Math.round(decoded.naturalHeight * scale));
      const context = canvas.getContext('2d');
      if (!context) throw new Error('Image could not be compressed');
      context.fillStyle = '#fff';
      context.fillRect(0, 0, canvas.width, canvas.height);
      context.drawImage(decoded, 0, 0, canvas.width, canvas.height);
      for (const quality of [0.85, 0.7, 0.55]) {
        const dataUrl = canvas.toDataURL('image/jpeg', quality);
        const prefix = 'data:image/jpeg;base64,';
        if (dataUrl.startsWith(prefix) && dataUrl.length - prefix.length <= MAX_ENCODED_BYTES) {
          return toPayload(dataUrl, 'image/jpeg');
        }
      }
    }
    throw new Error('Image could not be compressed');
  } finally {
    URL.revokeObjectURL(url);
  }
}

export function imageUploadErrorMessage(error: HttpErrorResponse, fallback: string): string {
  if (error.status === 413) return 'The image upload is too large for the server. Please try a smaller image.';
  if (error.status === 0) return 'The image upload was interrupted. Check your connection and try again.';
  const message = typeof error.error?.message === 'string' ? error.error.message : '';
  if (/JSON (?:conversion|parse)|Unexpected end-of-input|HttpMessageNotReadableException|JsonMappingException/i.test(message)) {
    return 'The image upload was incomplete. Please try again.';
  }
  return message || fallback;
}
