import { createFileRoute } from "@tanstack/react-router";
import { FeaturesShowcase } from "@/components/site/FeaturesShowcase";
import { Preview } from "@/components/site/HomeSections";
import { pageHead } from "@/lib/site";

export const Route = createFileRoute("/features")({
  head: () =>
    pageHead(
      "Features & Notification Engine — HostelGrid",
      "Explore HostelGrid's proactive in-app alerts engine, 5 operational alert triggers, and 7 free 1-tap WhatsApp message templates.",
    ),
  component: Page,
});

function Page() {
  return (
    <div className="min-h-screen">
      <FeaturesShowcase />
      <Preview />
    </div>
  );
}
