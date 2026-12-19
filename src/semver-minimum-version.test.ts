import { isBelowMinimumVersion } from './semver-minimum-version';

const semverMinimumVersionTestCases: Array<[string, string, boolean]> = [
  ['8.71.1-rc.1', '8.71.1', true],
  ['8.71.0', '8.71.1', true],
  ['8.71.1', '8.71.1', false],
  ['8.71.2-rc.1', '8.71.1', false],
  ['10.0.0', '9.0.0', false],
  ['9.0.0', '10.0.0', true],
  ['1.10.0', '1.9.0', false],
  ['1.2.10', '1.2.9', false],
  ['1.0.0', '1.0.0-rc.1', false],
  ['1.0.0-rc.1', '1.0.0', true],
  ['1.0.0-alpha', '1.0.0-alpha.1', true],
  ['1.0.0-alpha.1', '1.0.0-alpha', false],
  ['1.0.0-beta.11', '1.0.0-beta.2', false],
  ['1.0.0-beta.2', '1.0.0-beta.11', true],
  ['1.0.0-alpha.1', '1.0.0-beta', true],
  ['1.0.0-alpha.beta', '1.0.0-alpha.1', false],
  ['1.0.0-alpha.1', '1.0.0-alpha.beta', true],
  ['1.0.0-1', '1.0.0-alpha', true],
  ['1.0.0-alpha', '1.0.0-1', false],
  ['1.0.0-rc.1', '1.0.0-rc', false],
  ['1.0.0+build.5', '1.0.0', false],
  ['1.0.0', '1.0.0+build.5', false],
  ['1.0.0-rc.1+build.5', '1.0.0-rc.2', true],
  ['1.0.0-alpha', '1.0.0-alpha', false],
  ['1.0.0', '1.0.0', false],
];

test.each(semverMinimumVersionTestCases)(
  'isBelowMinimumVersion(%p, %p) returns %p',
  (version, minimumVersion, expected) => {
    expect(isBelowMinimumVersion(version, minimumVersion)).toBe(expected);
  },
);

test('isBelowMinimumVersion throws an error naming a malformed version', () => {
  expect(() => isBelowMinimumVersion('8.71', '8.71.1')).toThrow('8.71');
});

test('isBelowMinimumVersion throws an error naming a malformed minimum version', () => {
  expect(() => isBelowMinimumVersion('8.71.1', '8.71')).toThrow('8.71');
});
