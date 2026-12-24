import { createFileRoute } from "@tanstack/react-router";
import {
  LateFeeCalculator,
  WhatsAppSimulatorSection,
  FinalCTA,
} from "@/components/site/HomeSections";
import { pageHead } from "@/lib/site";

export const Route = createFileRoute("/automations")({
  head: () =>
    pageHead(
      "Automations — HostelGrid Rent, Receipts & Admissions",
      "Explore rent follow-up tools, Promise-to-Pay scheduling, 1-tap ₹0 WhatsApp receipts, and 60-second digital tenant admission in HostelGrid.",
    ),
  component: AutomationsPage,
});

function AutomationsPage() {
  return (
    <div className="pt-6">
      <LateFeeCalculator />
      <WhatsAppSimulatorSection />
      <FinalCTA />
    </div>
  );
}
