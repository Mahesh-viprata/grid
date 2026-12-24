import { Children, Fragment, isValidElement, type ReactNode } from "react";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";

const BR = /<br\s*\/?>/i;

/** Markdown tables can't hold real line breaks, so authors write <br>. Render them as breaks. */
function withBreaks(children: ReactNode): ReactNode {
  return Children.map(children, (child) => {
    if (typeof child !== "string" || !BR.test(child)) return child;
    return child.split(/<br\s*\/?>/i).map((part, i) => (
      <Fragment key={i}>
        {i > 0 && <br />}
        {part}
      </Fragment>
    ));
  });
}

function textOf(node: ReactNode): string {
  if (typeof node === "string" || typeof node === "number") return String(node);
  if (Array.isArray(node)) return node.map(textOf).join("");
  if (isValidElement<{ children?: ReactNode }>(node)) return textOf(node.props.children);
  return "";
}

function slug(text: string) {
  return text
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "");
}

export function MarkdownDoc({
  source,
  eyebrow,
  headingOffset = 0,
}: {
  source: string;
  eyebrow?: string;
  headingOffset?: 0 | 1;
}) {
  // "On this page" navigation, only for full documents with several sections.
  const toc =
    headingOffset === 0
      ? source
          .split("\n")
          .filter((line) => /^## /.test(line))
          .map((line) => line.replace(/^## /, "").replace(/[*_`]/g, "").trim())
          .map((title) => ({ title, id: slug(title) }))
      : [];
  const showToc = toc.length >= 4;

  return (
    <section className="relative">
      <div className="pointer-events-none absolute inset-x-0 top-0 h-80 bg-glow" />
      <div
        className={
          showToc
            ? "relative mx-auto max-w-6xl px-5 py-16 md:py-24 lg:grid lg:grid-cols-[15rem_minmax(0,1fr)] lg:gap-12"
            : "relative mx-auto max-w-4xl px-5 py-16 md:py-24"
        }
      >
        {showToc && (
          <nav aria-label="On this page" className="mb-10 lg:mb-0">
            <div className="lg:sticky lg:top-24">
              <p className="mb-3 font-mono text-xs font-bold uppercase tracking-wider text-muted-foreground">
                On this page
              </p>
              <ol className="max-h-[70vh] space-y-0.5 overflow-y-auto border-l border-surface pr-2 text-sm">
                {toc.map(({ title, id }) => (
                  <li key={id}>
                    <a
                      href={`#${id}`}
                      className="-ml-px block border-l-2 border-transparent py-1.5 pl-3 text-muted-foreground transition-colors hover:border-primary hover:text-foreground"
                    >
                      {title}
                    </a>
                  </li>
                ))}
              </ol>
            </div>
          </nav>
        )}
        <div className="min-w-0">
          {eyebrow && (
            <span className="mb-6 inline-block rounded-full border border-primary/40 bg-primary/10 px-3 py-1 font-mono text-xs text-cyan">
              {eyebrow}
            </span>
          )}
          <article className="prose-doc">
            <ReactMarkdown
              remarkPlugins={[remarkGfm]}
              components={{
                h1: ({ children }) => (headingOffset ? <h2>{children}</h2> : <h1>{children}</h1>),
                h2: ({ children }) =>
                  headingOffset ? (
                    <h3>{children}</h3>
                  ) : (
                    <h2 id={slug(textOf(children))}>{children}</h2>
                  ),
                h3: ({ children }) => (headingOffset ? <h4>{children}</h4> : <h3>{children}</h3>),
                pre: ({ children }) => (
                  <pre tabIndex={0} aria-label="WhatsApp message template">
                    {children}
                  </pre>
                ),
                table: ({ children, node }) => {
                  const heading = source
                    .split("\n")
                    .slice(0, node?.position?.start.line ?? 0)
                    .reverse()
                    .find((line) => /^#{1,6} /.test(line))
                    ?.replace(/^#{1,6} /, "");
                  return (
                    <div
                      tabIndex={0}
                      role="region"
                      aria-label={heading ?? "Comparison table"}
                      className="doc-table overflow-x-auto"
                    >
                      <table>{children}</table>
                    </div>
                  );
                },
                th: ({ children }) => <th scope="col">{withBreaks(children)}</th>,
                td: ({ children }) => <td>{withBreaks(children)}</td>,
              }}
            >
              {source}
            </ReactMarkdown>
          </article>
        </div>
      </div>
    </section>
  );
}
