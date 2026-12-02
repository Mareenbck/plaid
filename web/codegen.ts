import type { CodegenConfig } from '@graphql-codegen/cli';

const config: CodegenConfig = {
  schema: '../api/schema.graphql',
  documents: ['src/**/*.gql.ts'],
  generates: {
    'src/graphql/generated.d.ts': {
      plugins: ['typescript', 'typescript-operations'],
      config: {
        // `erasableSyntaxOnly` in tsconfig forbids TS enums: emit string unions instead.
        enumsAsTypes: true,
      },
    },
  },
};

export default config;
