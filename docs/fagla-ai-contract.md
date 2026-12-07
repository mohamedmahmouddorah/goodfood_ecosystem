# Fagla recommendation provider contract

Phase 4 runs locally. `ChefRecommendationProvider` is an optional boundary for an approved, read-only recommendation proxy. The app currently supplies no provider, endpoint, credentials, or network request for AI.

## Required server interface

Use an existing team-approved HTTPS route with a server-verified GoodFood customer session. The service owner supplies the route and authorization requirements. Provider credentials belong in the server's secret store. For browser clients, the route needs an explicit origin policy for the approved GoodFood origins.

The client sends one JSON body per recommendation turn. The body is limited to three unique, currently eligible meal IDs and structured menu criteria. Prices use the existing menu's numeric units.

```json
{
  "version": 1,
  "candidateIds": ["meal-123", "meal-456"],
  "criteria": {
    "categories": ["burgers"],
    "budget": 250,
    "preferredIngredients": [],
    "excludedIngredients": ["onion"],
    "spice": "mild",
    "light": false
  }
}
```

Use `null` for an unspecified budget or spice preference and empty arrays for unspecified categories or ingredients. Category values use existing `MealCategory.key` values. The ingredient vocabulary is defined in `ChefMenuAssistant`. The service can hydrate the candidate IDs from its approved menu read interface. It receives no message text, conversation history, order IDs, order details, profile fields, or table identifiers.

Success returns a complete ordering of the submitted candidate set:

```json
{
  "version": 1,
  "rankedMealIds": ["meal-456", "meal-123"]
}
```

Use HTTP 400 for invalid criteria, 401/403 for unavailable authorization, 429 for throttling, and 5xx for service failure. Responses contain no free-form instructions, write actions, invented IDs, or replacement prices. A future adapter should bound response size, enforce the version and schema, and fit within the client's two-second provider deadline.

## Client guardrails

The local engine filters real menu records before the call. The adapter's result must be a permutation of the eligible IDs, with no missing, duplicate, or additional IDs. The chat displays the original menu objects and uses local ordering on errors, timeouts, or invalid results. Cheapest-first requests stay local. An integrated client should identify assisted ranking in the UI when used.

Order conversation stays on the existing authorized, read-only order stream. Any future order-aware AI requires its own approved authorization and data-minimization design. This ranking contract carries no order fields or write operations. Existing availability checks, customization, cart pricing, and customer confirmation still govern every Add to Cart action.
