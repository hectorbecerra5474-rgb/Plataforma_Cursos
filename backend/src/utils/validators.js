const UUID_REGEX =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

const CARD_RESOURCE_KINDS = ['latex', 'code', 'image', 'text'];
const DEFAULT_MATCHING_INSTRUCTION = 'Relaciona los pares correspondientes';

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
 * Extracts an 11-character YouTube video ID from standard YouTube URLs.
 * Supports youtube.com/watch?v=, youtu.be/, youtube.com/embed/, youtube.com/shorts/.
 * Returns null if the URL is not a valid YouTube link with an 11-char ID.
 */
function extractYoutubeVideoId(rawUrl) {
  if (typeof rawUrl !== 'string' || rawUrl.trim().length === 0) {
    return null;
  }

  let parsed;
  try {
    parsed = new URL(rawUrl.trim());
  } catch {
    return null;
  }

  if (parsed.protocol !== 'http:' && parsed.protocol !== 'https:') {
    return null;
  }

  const host = parsed.hostname.replace(/^www\./, '').toLowerCase();
  let candidateId = null;

  if (host === 'youtu.be') {
    const segment = parsed.pathname.split('/').filter(Boolean)[0];
    candidateId = segment || null;
  } else if (
    host === 'youtube.com' ||
    host === 'm.youtube.com' ||
    host === 'youtube-nocookie.com'
  ) {
    if (parsed.pathname === '/watch') {
      candidateId = parsed.searchParams.get('v');
    } else {
      const match = parsed.pathname.match(/^\/(?:embed|shorts)\/([^/?#]+)/);
      candidateId = match ? match[1] : null;
    }
  }

  if (candidateId && /^[a-zA-Z0-9_-]{11}$/.test(candidateId)) {
    return candidateId;
  }
  return null;
}

function validateCardResource(resource, fieldLabel = 'resource') {
  if (!isPlainObject(resource)) {
    return `Invalid ${fieldLabel}: must be an object`;
  }
  if (!CARD_RESOURCE_KINDS.includes(resource.kind)) {
    return `Invalid ${fieldLabel}.kind. Allowed: ${CARD_RESOURCE_KINDS.join(', ')}`;
  }
  if (typeof resource.value !== 'string' || resource.value.trim().length === 0) {
    return `Invalid ${fieldLabel}.value: must be a non-empty string`;
  }
  if (
    resource.language !== undefined &&
    resource.language !== null &&
    typeof resource.language !== 'string'
  ) {
    return `Invalid ${fieldLabel}.language: must be a string or null`;
  }
  return null;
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
      return validateCardResource(content.resource, 'CARD resource');
    }

    case 'MULTIPLE_CHOICE': {
      if (
        typeof content.question !== 'string' ||
        content.question.trim().length === 0
      ) {
        return 'Invalid MULTIPLE_CHOICE content: question must be a non-empty string';
      }
      if (!Array.isArray(content.options) || content.options.length < 2) {
        return 'Invalid MULTIPLE_CHOICE content: options must be an array with at least 2 items';
      }
      let hasCorrect = false;
      for (let i = 0; i < content.options.length; i += 1) {
        const opt = content.options[i];
        if (!isPlainObject(opt)) {
          return `Invalid MULTIPLE_CHOICE option at index ${i}: must be an object`;
        }
        if (typeof opt.id !== 'string' || opt.id.trim().length === 0) {
          return `Invalid MULTIPLE_CHOICE option at index ${i}: id must be a non-empty string`;
        }
        if (typeof opt.text !== 'string' || opt.text.trim().length === 0) {
          return `Invalid MULTIPLE_CHOICE option at index ${i}: text must be a non-empty string`;
        }
        if (typeof opt.isCorrect !== 'boolean') {
          return `Invalid MULTIPLE_CHOICE option at index ${i}: isCorrect must be a boolean`;
        }
        if (opt.isCorrect) {
          hasCorrect = true;
        }
      }
      if (!hasCorrect) {
        return 'Invalid MULTIPLE_CHOICE content: at least 1 option must have isCorrect === true';
      }
      if (
        content.explanation !== undefined &&
        typeof content.explanation !== 'string'
      ) {
        return 'Invalid MULTIPLE_CHOICE content: explanation must be a string';
      }
      return null;
    }

    case 'TRUE_FALSE': {
      if (
        typeof content.question !== 'string' ||
        content.question.trim().length === 0
      ) {
        return 'Invalid TRUE_FALSE content: question must be a non-empty string';
      }
      if (typeof content.correctAnswer !== 'boolean') {
        return 'Invalid TRUE_FALSE content: correctAnswer must be a boolean';
      }
      if (
        content.explanation !== undefined &&
        typeof content.explanation !== 'string'
      ) {
        return 'Invalid TRUE_FALSE content: explanation must be a string';
      }
      return null;
    }

    case 'MATCHING': {
      if (
        content.instruction !== undefined &&
        typeof content.instruction !== 'string'
      ) {
        return 'Invalid MATCHING content: instruction must be a string';
      }
      if (!Array.isArray(content.pairs) || content.pairs.length < 2) {
        return 'Invalid MATCHING content: pairs must be an array with at least 2 items';
      }
      for (let i = 0; i < content.pairs.length; i += 1) {
        const pair = content.pairs[i];
        if (!isPlainObject(pair)) {
          return `Invalid MATCHING pair at index ${i}: must be an object`;
        }
        if (typeof pair.id !== 'string' || pair.id.trim().length === 0) {
          return `Invalid MATCHING pair at index ${i}: id must be a non-empty string`;
        }
        const leftErr = validateCardResource(
          pair.left,
          `MATCHING pair[${i}].left`
        );
        if (leftErr) {
          return leftErr;
        }
        if (typeof pair.right !== 'string' || pair.right.trim().length === 0) {
          return `Invalid MATCHING pair at index ${i}: right must be a non-empty string`;
        }
      }
      return null;
    }

    case 'VIDEO': {
      if (typeof content.url !== 'string' || content.url.trim().length === 0) {
        return 'Invalid VIDEO content: url must be a non-empty string';
      }
      const extractedId = extractYoutubeVideoId(content.url);
      if (!extractedId) {
        return 'Invalid VIDEO content: url must be a valid YouTube URL with an 11-character videoId';
      }
      if (
        content.videoId !== undefined &&
        content.videoId !== null &&
        (typeof content.videoId !== 'string' ||
          !/^[a-zA-Z0-9_-]{11}$/.test(content.videoId.trim()))
      ) {
        return 'Invalid VIDEO content: videoId must be an 11-character YouTube ID';
      }
      if (content.title !== undefined && typeof content.title !== 'string') {
        return 'Invalid VIDEO content: title must be a string';
      }
      if (
        content.caption !== undefined &&
        typeof content.caption !== 'string'
      ) {
        return 'Invalid VIDEO content: caption must be a string';
      }
      return null;
    }

    case 'BUILD':
      return null;

    default:
      return `Unsupported block type: ${type}`;
  }
}

/**
 * Normalizes optional fields and derived values before persistence.
 */
function normalizeBlockContent(type, content) {
  switch (type) {
    case 'CARD':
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

    case 'MULTIPLE_CHOICE':
      return {
        question: content.question.trim(),
        options: content.options.map((opt) => ({
          id: opt.id.trim(),
          text: opt.text.trim(),
          isCorrect: opt.isCorrect,
        })),
        explanation:
          typeof content.explanation === 'string'
            ? content.explanation.trim()
            : '',
      };

    case 'TRUE_FALSE':
      return {
        question: content.question.trim(),
        correctAnswer: content.correctAnswer,
        explanation:
          typeof content.explanation === 'string'
            ? content.explanation.trim()
            : '',
      };

    case 'MATCHING': {
      const rawInstruction =
        typeof content.instruction === 'string' ? content.instruction.trim() : '';
      return {
        instruction:
          rawInstruction.length > 0
            ? rawInstruction
            : DEFAULT_MATCHING_INSTRUCTION,
        pairs: content.pairs.map((pair) => ({
          id: pair.id.trim(),
          left: {
            kind: pair.left.kind,
            value: pair.left.value,
          },
          right: pair.right.trim(),
        })),
      };
    }

    case 'VIDEO': {
      const videoId =
        typeof content.videoId === 'string' &&
        /^[a-zA-Z0-9_-]{11}$/.test(content.videoId.trim())
          ? content.videoId.trim()
          : extractYoutubeVideoId(content.url);
      return {
        title: typeof content.title === 'string' ? content.title.trim() : '',
        url: content.url.trim(),
        videoId,
        caption:
          typeof content.caption === 'string' ? content.caption.trim() : '',
      };
    }

    default:
      return content;
  }
}

module.exports = {
  CARD_RESOURCE_KINDS,
  DEFAULT_MATCHING_INSTRUCTION,
  extractYoutubeVideoId,
  isValidUuid,
  isPlainObject,
  validateBlockContent,
  normalizeBlockContent,
};
