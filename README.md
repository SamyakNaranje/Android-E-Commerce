# Beauty Hub Android E-Commerce

Full Android replica of [Beauty Hub web application](https://github.com/SamyakNaranje/E-Commerce-Application). Original repository remains unchanged.

## Architecture
Flutter Android client, existing Go MVC/Gin API and MySQL backend. HTTPS only in production; no direct database access. Preserve existing authentication and session contracts. Any required backend compatibility changes must be isolated here and deployed separately after approval.

## Feature parity
- Customer: registration, login/logout, profile, password recovery, catalog, categories, brands, search/filter, cart, wishlist, wholesale, addresses, delivery eligibility, pickup, coupons, checkout, UPI, payment status, orders, cancellation, invoice, shipment, refunds, reviews, notifications.
- Admin: dashboard, administrators, products/images/categories, inventory and adjustment history, customers, orders, payment verification and cash payments, delivery executives and assignments, delivery areas, shipments, refunds, review moderation, coupons, sales/margin/best-seller reports and CSV exports.
- Delivery executive: login, assigned orders, acceptance, delivery status and cash collection.

## Design parity
Use original storefront and account/admin templates and CSS as reference. Preserve branding, colors, typography, imagery and workflows. Verify each screen against web version.

## Roadmap
- [x] New repository verified
- [x] Original repository tree and API routes reviewed
- [ ] Detailed screen and API contract audit
- [ ] Flutter scaffold and CI
- [ ] Theme and navigation
- [ ] Customer screens
- [ ] Admin screens
- [ ] Delivery executive screens
- [ ] Payment and security integration
- [ ] Functional and visual parity tests
- [ ] Release APK

Never commit production credentials. Payment success must be verified by the backend, not inferred from an Android UPI intent result.
