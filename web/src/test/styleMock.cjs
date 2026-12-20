// CSS Modules in Jest: every class name resolves to its own key (styles.card === 'card').
module.exports = new Proxy({}, { get: (_target, key) => key });
