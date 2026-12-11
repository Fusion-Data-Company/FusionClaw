"use client";

import { useState } from "react";

/**
 * The whole product in two copyable lines: a curl for a human's terminal and a
 * sentence for an agent. Both point at files this deployment serves itself.
 */
export function CopyLine({ label, text, prompt = "$" }: { label: string; text: string; prompt?: string }) {
  const [copied, setCopied] = useState(false);
  async function copy() {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      const ta = document.createElement("textarea");
      ta.value = text;
      document.body.appendChild(ta);
      ta.select();
      document.execCommand("copy");
      document.body.removeChild(ta);
    }
    setCopied(true);
    window.setTimeout(() => setCopied(false), 1800);
  }
  return (
    <div style={{ marginBottom: 14 }}>
      <p className="elite-t6" style={{ color: "var(--elite-ink-3)", marginBottom: 6 }}>{label}</p>
      <div className="fc-install" style={{ display: "flex", alignItems: "center", gap: 10, maxWidth: "100%" }}>
        <span aria-hidden="true">{prompt}</span>
        <code
          data-testid="copy-text"
          style={{ flex: 1, minWidth: 0, overflowX: "auto", whiteSpace: "nowrap", fontFamily: "var(--font-jetbrains-mono), ui-monospace, monospace" }}
        >
          {text}
        </code>
        <button
          type="button"
          onClick={copy}
          className="btn btn-primary"
          data-copy-button
          aria-label={`Copy: ${label}`}
          style={{ padding: "6px 14px", fontSize: 13, flexShrink: 0 }}
        >
          {copied ? "Copied" : "Copy"}
        </button>
      </div>
    </div>
  );
}
