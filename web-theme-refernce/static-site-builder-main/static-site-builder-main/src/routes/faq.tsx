import { createFileRoute } from "@tanstack/react-router";
import ReactMarkdown from "react-markdown";
import {
  Accordion,
  AccordionItem,
  AccordionTrigger,
  AccordionContent,
} from "@/components/ui/accordion";
import { pageHead } from "@/lib/site";
import source from "@/content/faq.md?raw";

export const Route = createFileRoute("/faq")({
  head: () =>
    pageHead(
      "Frequently Asked Questions — HostelGrid",
      "Answers about HostelGrid's Android requirements, WhatsApp reminders, data privacy, resident imports, and closing your account.",
    ),
  component: FAQPage,
});
function FAQPage() {
  const questions = source
    .split(/^## /m)
    .slice(1)
    .map((section) => {
      const lineEnd = section.indexOf("\n");
      return { question: section.slice(0, lineEnd), answer: section.slice(lineEnd + 1).trim() };
    });
  return (
    <section className="mx-auto max-w-3xl px-5 py-16 md:py-24">
      <h1 className="mb-10 text-4xl font-bold md:text-5xl">Frequently Asked Questions</h1>
      <h2 className="sr-only">HostelGrid questions and answers</h2>
      <Accordion type="single" collapsible defaultValue="question-0" className="space-y-3">
        {questions.map(({ question, answer }, i) => (
          <AccordionItem
            key={question}
            value={`question-${i}`}
            className="rounded-xl border border-surface bg-card px-5"
          >
            <AccordionTrigger className="min-h-11 py-5 text-base font-semibold text-foreground">
              {question}
            </AccordionTrigger>
            <AccordionContent className="prose-doc text-body">
              <ReactMarkdown>{answer}</ReactMarkdown>
            </AccordionContent>
          </AccordionItem>
        ))}
      </Accordion>
    </section>
  );
}
