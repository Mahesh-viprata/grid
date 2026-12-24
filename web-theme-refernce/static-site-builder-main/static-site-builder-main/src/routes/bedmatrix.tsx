import { createFileRoute } from "@tanstack/react-router";
import { BedMatrixInteractivePlayground, FinalCTA } from "@/components/site/HomeSections";
import { pageHead } from "@/lib/site";

export const Route = createFileRoute("/bedmatrix")({
  head: () =>
    pageHead(
      "BedMatrix™ — HostelGrid Visual Bed Occupancy Engine",
      "Explore HostelGrid's floor-by-floor interactive bed map with live vacant, occupied, reserved, vacating, and maintenance status tracking.",
    ),
  component: BedMatrixPage,
});

function BedMatrixPage() {
  return (
    <div className="pt-6">
      <BedMatrixInteractivePlayground />
      <FinalCTA />
    </div>
  );
}
