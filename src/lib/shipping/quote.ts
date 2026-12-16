export const runtime = "nodejs";

// Placeholder shipping adapter. No provider credentials are configured yet, so this
// returns a clearly labelled provisional flat fee. Replace with a real JNE/J&T
// provider call before production; until then the quote is not a real tariff.
export type ShippingQuote = {
  provider: "jne" | "jnt";
  service: string;
  amountIdr: number;
  source: "placeholder";
};

export function getPlaceholderQuote(provider: "jne" | "jnt"): ShippingQuote {
  // shortcut: flat provisional fee; replaces a real provider query, upgrade when
  // an API key and verified tariff/dimensions exist.
  return {
    provider,
    service: "REG",
    amountIdr: 20000,
    source: "placeholder",
  };
}
