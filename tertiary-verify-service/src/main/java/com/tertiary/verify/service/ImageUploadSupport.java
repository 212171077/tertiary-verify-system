package com.tertiary.verify.service;

import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Base64;
import java.util.Iterator;
import java.util.Locale;
import javax.imageio.ImageIO;
import javax.imageio.ImageReadParam;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;
import javax.validation.ValidationException;

/** Accept only bounded, decoded images and normalize them for storage in the application's database. */
final class ImageUploadSupport {
    private static final int MAX_PROFILE_IMAGE_BYTES = 5 * 1024 * 1024;
    private static final int MAX_PROFILE_IMAGE_DIMENSION = 4096;
    private static final int NORMALIZED_PROFILE_IMAGE_DIMENSION = 512;
    private static final int MAX_STORED_PROFILE_IMAGE_BYTES = 512 * 1024;

    private ImageUploadSupport() {}

    static byte[] decodeAndNormalize(String encoded, String contentType) {
        byte[] bytes;
        try {
            bytes = Base64.getDecoder().decode(encoded);
        } catch (IllegalArgumentException | NullPointerException e) {
            throw new ValidationException("The selected image is not valid base64 data");
        }
        if (bytes.length == 0 || bytes.length > MAX_PROFILE_IMAGE_BYTES)
            throw new ValidationException("Images must be 5 MB or smaller");
        try {
            if (validateProfileImage(bytes, contentType) == null)
                throw new ValidationException("Only valid JPEG, PNG, or GIF images up to 4096 x 4096 pixels are supported");
            byte[] normalized = normalizeProfileImage(bytes);
            if (normalized == null) throw new ValidationException("The selected image could not be compressed");
            return normalized;
        } catch (IOException e) {
            throw new ValidationException("The selected file is not a valid image");
        }
    }

    static String jpegDataUrl(byte[] bytes) {
        return "data:image/jpeg;base64," + Base64.getEncoder().encodeToString(bytes);
    }

    private static String validateProfileImage(byte[] imageBytes, String claimedContentType)
            throws IOException {
        ImageInputStream input =
                ImageIO.createImageInputStream(new ByteArrayInputStream(imageBytes));
        if (input == null) {
            return null;
        }

        try {
            Iterator<ImageReader> readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) {
                return null;
            }

            ImageReader reader = readers.next();
            try {
                reader.setInput(input, true, true);
                String format = reader.getFormatName().toLowerCase(Locale.ROOT);
                String detectedContentType;
                if ("jpg".equals(format) || "jpeg".equals(format)) {
                    detectedContentType = "image/jpeg";
                } else if ("png".equals(format)) {
                    detectedContentType = "image/png";
                } else if ("gif".equals(format)) {
                    detectedContentType = "image/gif";
                } else {
                    return null;
                }

                int width = reader.getWidth(0);
                int height = reader.getHeight(0);
                if (!detectedContentType.equals(claimedContentType)
                        || width <= 0
                        || height <= 0
                        || width > MAX_PROFILE_IMAGE_DIMENSION
                        || height > MAX_PROFILE_IMAGE_DIMENSION) {
                    return null;
                }
                return detectedContentType;
            } finally {
                reader.dispose();
            }
        } finally {
            input.close();
        }
    }

    private static byte[] normalizeProfileImage(byte[] imageBytes) throws IOException {
        BufferedImage sourceImage = readProfileImage(imageBytes);
        if (sourceImage == null) {
            return null;
        }

        for (int maxDimension : new int[] {512, 384, 256}) {
            double scale =
                    Math.min(1.0, (double) maxDimension / Math.max(sourceImage.getWidth(), sourceImage.getHeight()));
            int width = Math.max(1, (int) Math.round(sourceImage.getWidth() * scale));
            int height = Math.max(1, (int) Math.round(sourceImage.getHeight() * scale));
            BufferedImage resizedImage = new BufferedImage(width, height, BufferedImage.TYPE_INT_RGB);
            Graphics2D graphics = resizedImage.createGraphics();
            try {
                graphics.setColor(Color.WHITE);
                graphics.fillRect(0, 0, width, height);
                graphics.setRenderingHint(
                        RenderingHints.KEY_INTERPOLATION,
                        RenderingHints.VALUE_INTERPOLATION_BICUBIC);
                graphics.drawImage(sourceImage, 0, 0, width, height, null);
            } finally {
                graphics.dispose();
            }

            ByteArrayOutputStream output = new ByteArrayOutputStream();
            if (!ImageIO.write(resizedImage, "jpeg", output)) {
                return null;
            }
            byte[] normalized = output.toByteArray();
            if (normalized.length <= MAX_STORED_PROFILE_IMAGE_BYTES) {
                return normalized;
            }
        }
        return null;
    }

    private static BufferedImage readProfileImage(byte[] imageBytes) throws IOException {
        ImageInputStream input =
                ImageIO.createImageInputStream(new ByteArrayInputStream(imageBytes));
        if (input == null) {
            return null;
        }

        try {
            Iterator<ImageReader> readers = ImageIO.getImageReaders(input);
            if (!readers.hasNext()) {
                return null;
            }

            ImageReader reader = readers.next();
            try {
                reader.setInput(input, true, true);
                int largestDimension = Math.max(reader.getWidth(0), reader.getHeight(0));
                int subsampling =
                        Math.max(
                                1,
                                (int)
                                        Math.ceil(
                                                (double) largestDimension
                                                        / NORMALIZED_PROFILE_IMAGE_DIMENSION));
                ImageReadParam readParam = reader.getDefaultReadParam();
                readParam.setSourceSubsampling(subsampling, subsampling, 0, 0);
                return reader.read(0, readParam);
            } finally {
                reader.dispose();
            }
        } finally {
            input.close();
        }
    }

}
