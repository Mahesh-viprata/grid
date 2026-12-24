import { createFileRoute } from "@tanstack/react-router";
import { MarkdownDoc } from "@/components/site/MarkdownDoc";
import { pageHead } from "@/lib/site";
import source from "@/content/guarantees.md?raw";
export const Route = createFileRoute("/testimonials")({
  head: () =>
    pageHead(
      "Operational Guarantees — HostelGrid",
      "Review HostelGrid's operational guarantees for multi-floor properties, booking discipline, cash flow, departure settlements, and data privacy.",
    ),
  component: GuaranteesPage,
});
function GuaranteesPage() {
  return <MarkdownDoc source={source} eyebrow="OPERATIONAL VALIDATION" />;
}
