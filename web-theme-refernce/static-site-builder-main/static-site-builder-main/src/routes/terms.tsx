import { createFileRoute } from "@tanstack/react-router";
import { MarkdownDoc } from "@/components/site/MarkdownDoc";
import { pageHead } from "@/lib/site";
import doc from "@/content/terms-of-service.md?raw";

export const Route = createFileRoute("/terms")({
  head: () =>
    pageHead(
      "Terms of Service — HostelGrid",
      "Terms of Service covering data ownership, usage and liability for HostelGrid.",
    ),
  component: Page,
});

function Page() {
  return (
    <>
      <MarkdownDoc source={doc} eyebrow="TERMS OF SERVICE" />
    </>
  );
}
