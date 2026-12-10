import { cn } from "@/lib/cn";

/** NopQueue red: the "nop" that breaks the queue. Fixed, so the logo looks the same in every theme. */
const NOP_RED = "#E5335A";

const PEOPLE_LEFT = [
  { x: 14, opacity: 0.45 },
  { x: 40, opacity: 0.7 },
  { x: 66, opacity: 1 },
];
const PEOPLE_RIGHT = [
  { x: 218, opacity: 1 },
  { x: 244, opacity: 0.7 },
];

function Person({ x, opacity }: { x: number; opacity: number }) {
  return (
    <g opacity={opacity}>
      <circle cx={x} cy={23} r={7.5} />
      <path d={`M${x - 10} 60V44.5a10 10 0 0 1 20 0V60z`} />
    </g>
  );
}

/**
 * The NopQueue logo: a queue of people broken by the word "nop".
 * People use `currentColor` (set it with a text colour class), "nop" is always NopQueue red.
 * Same drawing as `/nopqueue-logo.svg` in `public/`.
 */
export function NopQueueLogo({ className, title = "NopQueue" }: { className?: string; title?: string }) {
  return (
    <svg
      xmlns="http://www.w3.org/2000/svg"
      viewBox="0 8 258 72"
      role="img"
      aria-label={title}
      className={cn("h-12 w-auto text-[var(--color-foreground)]", className)}
    >
      <title>{title}</title>
      <g fill="currentColor">
        {PEOPLE_LEFT.map((p) => (
          <Person key={p.x} {...p} />
        ))}
        {PEOPLE_RIGHT.map((p) => (
          <Person key={p.x} {...p} />
        ))}
      </g>
      <g fill="none" stroke={NOP_RED} strokeWidth={9} strokeLinecap="round">
        <path d="M96.5 55.5V45a10.5 10.5 0 0 1 21 0v10.5" />
        <circle cx={142} cy={45} r={10.5} />
        <path d="M166.5 34.5V72" />
        <circle cx={177} cy={45} r={10.5} />
      </g>
    </svg>
  );
}

/** Square app mark (sidebar, favicon): "nop" over a small queue, on NopQueue red. Same as `/nopqueue-mark.svg`. */
export function NopQueueMark({ className }: { className?: string }) {
  return <img src="/nopqueue-mark.svg" alt="" aria-hidden className={cn("size-8 shrink-0", className)} />;
}
