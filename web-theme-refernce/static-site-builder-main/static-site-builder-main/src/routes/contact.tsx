import { createFileRoute } from "@tanstack/react-router";
import { MarkdownDoc } from "@/components/site/MarkdownDoc";
import { pageHead } from "@/lib/site";
import doc from "@/content/contact-and-company.md?raw";

export const Route = createFileRoute("/contact")({
  head: () =>
    pageHead(
      "Contact HostelGrid — Hyderabad, India & Support",
      "Reach HostelGrid support in Hyderabad, India. Email support with a targeted 4 business hour response time.",
    ),
  component: Page,
});

function Page() {
  return (
    <>
      <MarkdownDoc source={doc} eyebrow="HYDERABAD, INDIA" />
    </>
  );
}
