import { createFileRoute } from "@tanstack/react-router";
import { MarkdownDoc } from "@/components/site/MarkdownDoc";
import { pageHead } from "@/lib/site";
import doc from "@/content/privacy-policy.md?raw";

export const Route = createFileRoute("/privacy")({
  head: () =>
    pageHead(
      "Privacy Policy — HostelGrid",
      "Privacy policy for HostelGrid, the PG and hostel management app: what we collect, why, and your rights.",
    ),
  component: Page,
});

function Page() {
  return (
    <>
      <MarkdownDoc source={doc} eyebrow="PRIVACY POLICY" />
    </>
  );
}
