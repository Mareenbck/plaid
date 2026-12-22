// jsdom without fetch's Response: Node's is passed on, so that tests can build HTTP errors as Apollo sees them
// (ServerError carries the Response it failed on, e.g. a 429).
const { TestEnvironment } = require('jest-environment-jsdom');

module.exports = class JsdomWithFetchEnvironment extends TestEnvironment {
  constructor(config, context) {
    super(config, context);
    this.global.Response = Response;
  }
};
