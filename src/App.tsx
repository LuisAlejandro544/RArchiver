/**
 * @license
 * SPDX-License-Identifier: Apache-2.0
 *
 * Entorno web mínimo solicitado para RArchiver.
 * La aplicación móvil real (.apk) reside en /rust (núcleo en Rust 1.100.1)
 * y /mobile (interfaz Flutter 3.50.3 + Dart 3.14.3).
 */

export default function App() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-white text-slate-900">
      <h1 className="text-4xl font-semibold tracking-tight">Hello World</h1>
    </main>
  );
}
