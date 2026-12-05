import { hello } from './index';
import { resolve } from 'node:path';

describe('package entry point', () => {
  test('resolves the package directory through its declared main entry', () => {
    const packageDirectory = resolve(__dirname, '..');

    expect(require.resolve(packageDirectory)).toBe(
      resolve(packageDirectory, 'bin/index.js'),
    );
  });
});

describe('index', () => {
  test('hello', async () => {
    const res = hello('test');
    expect(res).toEqual('hello test');
  });
});
