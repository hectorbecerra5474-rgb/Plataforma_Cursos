const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const CARD_RESOURCE_KINDS = ['latex', 'code', 'image', 'text'];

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

    case 'CARD': {
      if (
        typeof content.title !== 'string' ||
        content.title.trim().length === 0
      ) {
        return 'Invalid CARD block content: title must be a non-empty string';
      }
      if (content.tag !== undefined && typeof content.tag !== 'string') {
        return 'Invalid CARD block content: tag must be a string';
      }
      if (
        content.description !== undefined &&
        typeof content.description !== 'string'
      ) {
        return 'Invalid CARD block content: description must be a string';
      }
      if (!isPlainObject(content.resource)) {
        return 'Invalid CARD block content: resource must be an object';
      }
      if (!CARD_RESOURCE_KINDS.includes(content.resource.kind)) {
        return `Invalid CARD resource.kind. Allowed: ${CARD_RESOURCE_KINDS.join(', ')}`;
      }
      if (
        typeof content.resource.value !== 'string' ||
        content.resource.value.trim().length === 0
      ) {
        return 'Invalid CARD resource.value: must be a non-empty string';
      }
      if (
        content.resource.language !== undefined &&
        content.resource.language !== null &&
        typeof content.resource.language !== 'string'
      ) {
        return 'Invalid CARD resource.language: must be a string or null';
      }
      return null;
    }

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

/**
 * Normalizes optional fields in CARD content before persistence.
 */
function normalizeBlockContent(type, content) {
  if (type !== 'CARD') return content;
  return {
    title: content.title.trim(),
    tag: typeof content.tag === 'string' ? content.tag.trim() : '',
    description:
      typeof content.description === 'string'
        ? content.description.trim()
        : '',
    resource: {
      kind: content.resource.kind,
      value: content.resource.value,
      language:
        typeof content.resource.language === 'string' &&
        content.resource.language.trim().length > 0
          ? content.resource.language.trim()
          : null,
    },
  };
}

module.exports = {
  CARD_RESOURCE_KINDS,
  isValidUuid,
  isPlainObject,
  validateBlockContent,
  normalizeBlockContent,
};
