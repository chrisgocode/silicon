declare module '*.yaml' { const value: unknown; export default value }
declare module '*.jsonc?raw' { const text: string; export default text }
