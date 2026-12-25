// Files a test reads as text: `import x from '...' with { loader: 'text' }`.
declare module '*.dart' {
  const text: string;
  export default text;
}
declare module '*.css' {
  const text: string;
  export default text;
}
