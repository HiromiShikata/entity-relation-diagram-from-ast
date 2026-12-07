import * as fs from 'fs';
import * as path from 'path';

const isRecord = (value: unknown): value is Record<string, unknown> =>
  typeof value === 'object' && value !== null;

const getPackagesFromPackageLock = (
  parsedPackageLock: unknown,
): Record<string, unknown> => {
  if (!isRecord(parsedPackageLock)) {
    throw new Error('package-lock.json did not parse to an object');
  }
  const packages = parsedPackageLock.packages;
  if (!isRecord(packages)) {
    throw new Error('package-lock.json is missing a "packages" object');
  }
  return packages;
};

type MinimatchLockEntry = {
  key: string;
  version: string;
};

const isMinimatchPackageKey = (key: string): boolean =>
  key === 'node_modules/minimatch' || key.endsWith('/node_modules/minimatch');

const getMinimatchEntriesFromPackages = (
  packages: Record<string, unknown>,
): MinimatchLockEntry[] =>
  Object.entries(packages)
    .filter(([key]) => isMinimatchPackageKey(key))
    .map(([key, entry]) => {
      if (!isRecord(entry) || typeof entry.version !== 'string') {
        throw new Error(
          `package-lock.json entry "${key}" is missing a valid "version" string`,
        );
      }
      return { key, version: entry.version };
    });

const toComparableNumber = (
  majorPart: number,
  minorPart: number,
  patchPart: number,
): number => majorPart * 1000000 + minorPart * 1000 + patchPart;

const toComparableVersionNumber = (version: string): number => {
  const [major, minor, patch] = version
    .split('.')
    .map((part) => parseInt(part, 10));
  return toComparableNumber(major, minor, patch);
};

const isInsideVulnerableMinimatchRange = (version: string): boolean =>
  toComparableVersionNumber(version) >= toComparableVersionNumber('11.0.8') &&
  toComparableVersionNumber(version) < toComparableVersionNumber('11.0.10');

describe('minimatch dependency version in package-lock.json', () => {
  const packageLockPath = path.join(__dirname, '..', 'package-lock.json');
  const packageLockContent = fs.readFileSync(packageLockPath, 'utf-8');
  const parsed: unknown = JSON.parse(packageLockContent);
  const packages = getPackagesFromPackageLock(parsed);
  const crossSpawnEntries = getMinimatchEntriesFromPackages(packages);

  test('at least one node_modules/minimatch entry was found in package-lock.json', () => {
    expect(crossSpawnEntries.length).toBeGreaterThan(0);
  });

  const crossSpawnTestCases: Array<[string, string]> = crossSpawnEntries.map(
    (entry): [string, string] => [entry.key, entry.version],
  );

  test.each(crossSpawnTestCases)(
    'resolved minimatch version for package-lock.json entry "%s" (%s) is outside the vulnerable range 11.0.8 to 11.0.9 (GHSA-3924-r96c-gp9w)',
    (_key, version) => {
      expect(isInsideVulnerableMinimatchRange(version)).toEqual(false);
    },
  );
});
