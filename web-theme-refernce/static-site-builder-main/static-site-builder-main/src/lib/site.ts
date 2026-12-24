export const EMAIL = "support@hostelgrid.in";
export const MAIL_ACCESS = `mailto:${EMAIL}?subject=HostelGrid%20Early%20Access%20Request`;
export const MAIL_DEMO = `mailto:${EMAIL}?subject=Schedule%20HostelGrid%20Demo`;
export const MAIL_SALES = `mailto:${EMAIL}?subject=HostelGrid%20Enterprise%20Sales`;
export const SITE_TITLE = "HostelGrid";

export function pageHead(title: string, description: string) {
  return {
    meta: [
      { title },
      { name: "description", content: description },
      { property: "og:title", content: title },
      { property: "og:description", content: description },
      { property: "og:type", content: "website" },
      { name: "twitter:card", content: "summary_large_image" },
    ],
  };
}
