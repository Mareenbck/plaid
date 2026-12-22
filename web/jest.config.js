/** @type {import('jest').Config} */
export default {
  testEnvironment: '<rootDir>/jest.environment.cjs',
  testMatch: ['<rootDir>/src/**/*.spec.{ts,tsx}'],
  setupFilesAfterEnv: ['<rootDir>/src/setupTests.ts'],
  transform: {
    '^.+\\.(t|j)sx?$': [
      '@swc/jest',
      {
        jsc: {
          parser: { syntax: 'typescript', tsx: true },
          transform: { react: { runtime: 'automatic' } },
        },
      },
    ],
  },
  // Keep in sync with `paths` in tsconfig.app.json and `resolve.alias` in vite.config.ts.
  moduleNameMapper: {
    '^@components/(.*)$': '<rootDir>/src/components/$1',
    '^@graphql/(.*)$': '<rootDir>/src/graphql/$1',
    '^@scenes/(.*)$': '<rootDir>/src/scenes/$1',
    '\\.module\\.css$': '<rootDir>/src/test/styleMock.cjs',
  },
};
