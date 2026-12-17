# Phase 2 — source-based parity audit

Source: SamyakNaranje/E-Commerce-Application, main. Static inspection only; no runtime or visual comparison yet.

## Theme
Primary #762941; background #fffbf9; text #302125; muted #6e565d; border #edddd9; blush #f9e8e7; header #f6c9d8 to #fbe6ec; white cards; active #551c2d. Georgia/Times serif headings, system sans body, rounded buttons, animated cart, original hero and catalog images. Sources: views/live-storefront.html, views/shop.html, assets/account.css, assets/admin.css, assets/motion.css (motion file still to inspect).

## Screen parity
Customer: storefront, category previews, search/filter, product detail/share/reviews, guest cart and merge on login, wishlist, login/signup/reset, profile/avatar/photo, addresses, checkout delivery/pickup, coupons, UPI QR/reference/status, orders/invoice/cancel/shipment, refunds, notifications. Retail/wholesale accounts.
Admin: dashboard, inventory list/editor/history, categories/images, customers/wholesale approval, orders, delivery assignment and areas, cash and UPI verification, shipments, refunds, reviews, coupons, sales/margins/best sellers/CSV, administrators.
Delivery executive: assigned orders, accept, status, cash collection.

## Integration constraints
Login returns message and HttpOnly SameSite Strict session cookie, not bearer token JSON. Authentication reads session cookie. Mutating API requests require matching Origin or same-origin browser metadata; do not weaken server checks. Native client compatibility requires integration tests against approved HTTPS origin. Preserve idle expiry header X-Session-Idle-Until, activity endpoint, 401 handling, server role authorization. Money is integer paise; some response fields use mixed casing. Request body max 1 MiB. UPI status is server authoritative; poll every 5 seconds while payment screen active. Provider webhook is server-only. Password reset links need approved origin and deep-link handling. No Google login or OTP endpoints found in route inventory; do not claim those are implemented. No production credentials in repo.

## API inventory (94 explicit method/path registrations)
```text
POST /api/auth/register
POST /api/auth/login
POST /api/auth/logout
POST /api/auth/password/request
POST /api/auth/password/reset
GET /api/auth/me
GET /api/auth/profile
PUT /api/auth/profile
POST /api/auth/activity
PUT /api/auth/password
GET /api/admin/me
GET /api/cart
PUT /api/cart/:id
POST /api/cart/:id/increment
DELETE /api/cart/:id
GET /api/wishlist
PUT /api/wishlist/:id
DELETE /api/wishlist/:id
GET /api/products
GET /api/products/:id
GET /api/categories
GET /api/category-previews
POST /api/admin/administrators
GET /api/admin/inventory
POST /api/admin/inventory/:id/adjust
GET /api/admin/inventory/:id/history
GET /api/orders/:id/payment
POST /api/orders/:id/payment/reference
POST /api/payment-events/upi
GET /api/admin/payments
POST /api/admin/orders/:id/payment/verify
GET /api/orders
GET /api/orders/:id
GET /api/orders/:id/invoice
POST /api/orders/:id/cancel
GET /api/admin/orders
GET /api/admin/orders/:id
PUT /api/admin/orders/:id/status
GET /api/admin/delivery-executives
POST /api/admin/delivery-executives
DELETE /api/admin/delivery-executives/:id
PUT /api/admin/orders/:id/delivery-executive
PUT /api/admin/orders/:id/cash-payment
GET /api/delivery-executive/orders
PUT /api/delivery-executive/orders/:id/accept
PUT /api/delivery-executive/orders/:id/status
PUT /api/delivery-executive/orders/:id/cash-payment
GET /api/orders/:id/shipment
PUT /api/admin/orders/:id/shipment
GET /api/addresses
POST /api/addresses
PUT /api/addresses/:id
DELETE /api/addresses/:id
GET /api/delivery/:pin
GET /api/pickup
GET /api/admin/delivery-areas
POST /api/admin/delivery-areas
PUT /api/admin/delivery-areas/:id
GET /api/refunds
GET /api/admin/refunds
GET /api/products/:id/reviews
PUT /api/products/:id/review
DELETE /api/products/:id/review
GET /api/admin/reviews
PUT /api/admin/reviews/:id/moderation
GET /api/admin/dashboard
GET /api/admin/reports/sales
GET /api/admin/reports/margins
GET /api/admin/reports/sales.csv
GET /api/admin/reports/orders.csv
GET /api/admin/reports/best-sellers
GET /api/admin/customers
PUT /api/admin/customers/:id
GET /api/brands
GET /api/products/:id/wholesale
GET /api/admin/customers/:id/photo
GET /api/checkout/options
POST /api/checkout
GET /api/notifications
POST /api/notifications/read
POST /api/notifications/:id/read
POST /api/checkout/coupon
GET /api/checkout/coupons
POST /api/admin/coupons
GET /api/admin/coupons
DELETE /api/admin/coupons/:id
POST /api/admin/products/:id/images
DELETE /api/admin/products/:id/images/:image
POST /api/admin/products
PUT /api/admin/products/:id
DELETE /api/admin/products/:id
POST /api/admin/products/:id/activate
POST /api/admin/categories
PUT /api/admin/categories/:id
```

## Remaining verification
Controller-by-controller request/response schema extraction, full UI state mapping, image asset handling, exact font rendering, live test server, role and payment integration tests, screenshot comparison. No APK or Flutter implementation yet. Original repo unchanged.
