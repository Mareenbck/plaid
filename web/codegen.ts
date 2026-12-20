import type { CodegenConfig } from '@graphql-codegen/cli';

const config: CodegenConfig = {
  schema: '../api/schema.graphql',
  documents: ['src/**/*.gql.ts'],
  generates: {
    'src/graphql/generated.d.ts': {
      // typescript-operations is standalone since v7: adding the `typescript` plugin would declare enums twice.
      plugins: ['typescript-operations'],
      config: {
        // `erasableSyntaxOnly` in tsconfig forbids TS enums: emit string unions instead.
        enumsAsTypes: true,
        // Apollo's cache adds __typename to every query: reflect it so mocks match real responses.
        nonOptionalTypename: true,
      },
    },
  },
};

export default config;
