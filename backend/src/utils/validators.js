const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

/**
 * Checks whether a value is a valid UUID v1-v5 string.
 */
function isValidUuid(value) {
  return typeof value === 'string' && UUID_REGEX.test(value);
}

/**
 * Checks whether a value is a non-null plain object (not an array).
 */
function isPlainObject(value) {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

/**
 * Validates block content schema based on its polymorphic type.
 * Returns null when valid, or a descriptive error message string when invalid.
 */
function validateBlockContent(type, content) {
  if (!isPlainObject(content)) {
    return 'Invalid content: must be a JSON object';
  }

  switch (type) {
    case 'TEXT':
      if (
        typeof content.markdown !== 'string' ||
        content.markdown.trim().length === 0
      ) {
        return 'Invalid TEXT block content: markdown must be a non-empty string';
      }
      return null;

    case 'CARD':
    case 'MULTIPLE_CHOICE':
    case 'TRUE_FALSE':
    case 'MATCHING':
    case 'BUILD':
    case 'VIDEO':
      return null;

    default:
      return `Unsupported block type: ${type}`;
  }
}

module.exports = {
  isValidUuid,
  isPlainObject,
  validateBlockContent,
};
