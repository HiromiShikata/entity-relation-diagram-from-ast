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

type CrossSpawnLockEntry = {
  key: string;
  version: string;
};

const isCrossSpawnPackageKey = (key: string): boolean =>
  key === 'node_modules/cross-spawn' ||
  key.endsWith('/node_modules/cross-spawn');

const getCrossSpawnEntriesFromPackages = (
  packages: Record<string, unknown>,
): CrossSpawnLockEntry[] =>
  Object.entries(packages)
    .filter(([key]) => isCrossSpawnPackageKey(key))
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

const isAtLeastFixedCrossSpawnVersion = (version: string): boolean =>
  toComparableVersionNumber(version) >= toComparableVersionNumber('7.1.1');

describe('cross-spawn dependency version in package-lock.json', () => {
  const packageLockPath = path.join(__dirname, '..', 'package-lock.json');
  const packageLockContent = fs.readFileSync(packageLockPath, 'utf-8');
  const parsed: unknown = JSON.parse(packageLockContent);
  const packages = getPackagesFromPackageLock(parsed);
  const crossSpawnEntries = getCrossSpawnEntriesFromPackages(packages);

  test('at least one node_modules/cross-spawn entry was found in package-lock.json', () => {
    expect(crossSpawnEntries.length).toBeGreaterThan(0);
  });

  const crossSpawnTestCases: Array<[string, string]> = crossSpawnEntries.map(
    (entry): [string, string] => [entry.key, entry.version],
  );

  test.each(crossSpawnTestCases)(
    'resolved cross-spawn version for package-lock.json entry "%s" (%s) is at least 7.1.1 (GHSA-w3gc-668g-rf8f)',
    (_key, version) => {
      expect(isAtLeastFixedCrossSpawnVersion(version)).toEqual(true);
    },
  );
});
