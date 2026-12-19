type ParsedVersion = {
  major: string;
  minor: string;
  patch: string;
  prereleaseIdentifiers: string[];
};

const SEMVER_PATTERN =
  /^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|\d*[A-Za-z-][0-9A-Za-z-]*)(?:\.(?:0|[1-9]\d*|\d*[A-Za-z-][0-9A-Za-z-]*))*))?(?:\+[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*)?$/;

const NUMERIC_IDENTIFIER_PATTERN = /^\d+$/;

const parseVersion = (version: string): ParsedVersion => {
  const match = SEMVER_PATTERN.exec(version);
  if (match === null) {
    throw new Error(`Invalid SemVer version "${version}"`);
  }
  const [, major, minor, patch, prerelease] = match;
  return {
    major,
    minor,
    patch,
    prereleaseIdentifiers:
      prerelease === undefined ? [] : prerelease.split('.'),
  };
};

const compareNumericStrings = (left: string, right: string): number => {
  if (left.length !== right.length) {
    return left.length - right.length;
  }
  if (left === right) {
    return 0;
  }
  return left < right ? -1 : 1;
};

const compareCoreVersions = (
  left: ParsedVersion,
  right: ParsedVersion,
): number => {
  const majorDifference = compareNumericStrings(left.major, right.major);
  if (majorDifference !== 0) {
    return majorDifference;
  }
  const minorDifference = compareNumericStrings(left.minor, right.minor);
  if (minorDifference !== 0) {
    return minorDifference;
  }
  return compareNumericStrings(left.patch, right.patch);
};

const comparePrereleaseIdentifier = (left: string, right: string): number => {
  const isLeftNumeric = NUMERIC_IDENTIFIER_PATTERN.test(left);
  const isRightNumeric = NUMERIC_IDENTIFIER_PATTERN.test(right);
  if (isLeftNumeric && isRightNumeric) {
    return compareNumericStrings(left, right);
  }
  if (isLeftNumeric) {
    return -1;
  }
  if (isRightNumeric) {
    return 1;
  }
  if (left === right) {
    return 0;
  }
  return left < right ? -1 : 1;
};

const comparePrereleaseIdentifierLists = (
  left: string[],
  right: string[],
): number => {
  const [leftHead, ...leftTail] = left;
  const [rightHead, ...rightTail] = right;
  if (leftHead === undefined && rightHead === undefined) {
    return 0;
  }
  if (leftHead === undefined) {
    return -1;
  }
  if (rightHead === undefined) {
    return 1;
  }
  const difference = comparePrereleaseIdentifier(leftHead, rightHead);
  if (difference !== 0) {
    return difference;
  }
  return comparePrereleaseIdentifierLists(leftTail, rightTail);
};

const compareVersions = (left: ParsedVersion, right: ParsedVersion): number => {
  const coreDifference = compareCoreVersions(left, right);
  if (coreDifference !== 0) {
    return coreDifference;
  }
  const leftHasPrerelease = left.prereleaseIdentifiers.length > 0;
  const rightHasPrerelease = right.prereleaseIdentifiers.length > 0;
  if (!leftHasPrerelease && !rightHasPrerelease) {
    return 0;
  }
  if (!leftHasPrerelease) {
    return 1;
  }
  if (!rightHasPrerelease) {
    return -1;
  }
  return comparePrereleaseIdentifierLists(
    left.prereleaseIdentifiers,
    right.prereleaseIdentifiers,
  );
};

export const isBelowMinimumVersion = (
  version: string,
  minimumVersion: string,
): boolean =>
  compareVersions(parseVersion(version), parseVersion(minimumVersion)) < 0;
