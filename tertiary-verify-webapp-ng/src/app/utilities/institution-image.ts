export const INSTITUTION_PLACEHOLDER = 'assets/images/institution-placeholder.svg';

/** Keep configured institution images, but never show a generic person avatar. */
export function institutionImageSource(value: string | null | undefined): string {
  const source = value?.trim();
  if (!source || /(?:^|\/)(?:default_)?profile\.png(?:[?#].*)?$/i.test(source)) {
    return INSTITUTION_PLACEHOLDER;
  }
  return source;
}
