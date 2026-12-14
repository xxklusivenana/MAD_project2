# The Food Runner
## Project Overview
This is a food delivery platform that connects customers, restaurant staff, and delivery drivers through one synchronized application. It is designed to make the delivery process easier to follow by giving each participant the information and actions they need at the right point in an order's journey.

Rather than treating food delivery as a single checkout screen, The Food Runner coordinates three connected experiences: a customer placing and tracking an order, a restaurant receiving and preparing it, and a driver accepting and completing the delivery.

## Product Case Study
### The problem
Food delivery involves multiple participants who depend on accurate, timely information. Customers need to know whether an order has been accepted, prepared, picked up, and delivered. Restaurants need a clear view of incoming orders and the ability to update preparation status. Drivers need to identify eligible deliveries and avoid accepting an order that another driver has already claimed.

When these activities are disconnected, participants can receive inconsistent updates, perform actions they are not authorized to perform, or lack visibility into the order's progress.

### Target audience

| Audience | Primary need |
|----------|--------------|
| Customers | Discover restaurants and menus, place orders, and follow delivery progress |
| Restaurant staff | Receive orders, manage preparation, and update order status |
| Delivery drivers | View eligible deliveries, accept authorized assignments, and complete deliveries |

### Product goal
Build one application with three role-specific experiences and a shared order workflow. The application should keep order information synchronized while restricting each participant to the actions and data appropriate to their role.

### Constraints and assumptions
- The project is developed as a Flutter/Dart mobile application.
- Firebase provides authentication, cloud data storage, and supporting backend services.
- Customer, restaurant, and driver access must be separated by role and ownership.
- Order totals and critical order changes must be validated by trusted backend logic rather than relying only on client input.
- Driver assignment uses a deterministic, explainable heuristic. It is not a trained machine-learning model.
- Driver distance, speed, and traffic inputs may be simulated for project evaluation; they should not be presented as live routing data unless a real routing integration is added.
- A successful demonstration depends on configured Firebase services, valid test accounts, and an available network connection.

### MVP scope
The MVP focuses on the complete delivery workflow and the engineering challenges required to make it reliable.

1. Authenticate customer, restaurant, and driver accounts with role-specific permissions.
2. Search and filter restaurants, inspect categorized menus, and show item availability, pricing, and restaurant closed states.
3. Submit a validated order and expose only allowed status transitions to the appropriate participants.
4. Let a driver accept, reject, or complete only authorized assignments while preventing competing acceptance.
5. Persist completed orders and support one editable review per completed order, without exposing other customers' data.
6. Publish permission-safe driver coordinates and display route progress, stale-location, and location-loss states.
7. Evaluate driver-to-order assignment using distance, driver load, and simulated ETA; compare the result with a nearest-driver baseline.

## Feature Map

| Feature area | Customer | Restaurant | Driver |
|--------------|----------|------------|--------|
| Authentication | Sign in to customer account | Sign in to restaurant account | Sign in to driver account |
| Restaurant discovery | Search and filter restaurants | Manage incoming orders | View eligible deliveries |
| Menu | Browse categories, prices, availability | Manage or provide menu information | — |
| Order workflow | Place and track order | Accept, reject, and update preparation | Claim, pick up, and complete delivery |
| Live updates | See order status | See order changes | See assigned delivery status |
| Location | View delivery progress | View relevant order progress | Publish permitted location updates |
| History and reviews | View completed orders and submit an eligible review | View relevant order history | View relevant delivery information |

## Architecture Overview

The application uses Flutter for the user interface and Firebase for authentication, data persistence, and backend operations. Critical order actions are routed through Cloud Functions so that role checks, validation, and transaction-sensitive changes are not trusted to the client alone.

```mermaid
flowchart TD
    C[Customer App]
    R[Restaurant App]
    D[Driver App]

    C --> F[Flutter Application]
    R --> F
    D --> F

    F --> A[Firebase Authentication]
    F --> FS[Cloud Firestore]
    F --> CF[Cloud Functions]
    F --> ST[Firebase Storage]
    F --> MSG[Firebase Cloud Messaging]

    CF --> FS
    FS --> F
    MSG --> F
```

For the detailed data model, trust boundaries, security rules, and service interactions, see [ARCHITECTURE.md](ARCHITECTURE.md). For the security-specific record, see [SECURITY.md](SECURITY.md).

## Technology Stack

| Technology | Purpose |
|------------|---------|
| Flutter / Dart | Cross-platform application and role-specific screens |
| Firebase Authentication | User authentication |
| Cloud Firestore | User, restaurant, menu, order, driver, and assignment data |
| Cloud Functions | Trusted validation and critical order operations |
| Firebase Storage | File and media storage where used |
| Firebase Cloud Messaging | Push notifications where configured |
| Firebase Remote Config | Runtime configuration where used |
| Firebase Analytics | Application event analytics where configured |
| Firebase Crashlytics | Crash reporting where configured |

## Set Up & Testing
Visit [SETUP.md](SETUP.md) for setup & reproducible run/test instructions

## Limitations
- Driver distance, speed, and traffic may be simulated rather than obtained from a live routing provider.
- The assignment heuristic is deterministic and does not learn from historical delivery outcomes.
- ETA accuracy depends on the input data and does not guarantee an actual arrival time.
- Push notification delivery depends on device permissions, Firebase configuration, and network availability.
- Location updates can become stale or unavailable when a device loses permission, connectivity, or background execution.
- A classroom Firebase project is not equivalent to a production deployment with operational monitoring, abuse prevention, and service-level guarantees.
- Payment processing and production-grade payment security are outside the documented MVP unless separately implemented.
- Reviews must be protected against duplicate submissions and unauthorized access; moderation and abuse prevention may require additional work.

## Team Members & Primary Work Distribution
1. Janiya Green<br>
**Primary ownership: backend, data, security, and assignment logic**

- Data layer and Firestore integration
- Firebase authentication and role-specific access
- Firestore security rules
- Order status and workflow logic
- Driver location and delivery progress
- Order history and settings
- Driver-assignment logic and evaluation
- Unit tests and backend validation

**Supporting commits / pull requests:**
- https://github.com/xxklusivenana/MAD_project2/commit/691d202d42d57020c79859dcba122d19fef3a39a - [add flutter app base code, readme, and empty .md files to add on]
- https://github.com/xxklusivenana/MAD_project2/commit/79d52d6c6def0a8d1f6df7be0d76c3aa10e7dfc7 - [added firebase, configured variables in database, created .dm for collections, edited architecture.md]
- https://github.com/xxklusivenana/MAD_project2/commit/740de402ec5201744a3abc015da1d69e49984e15 - [added cloud functions, updated firestore rules]
- https://github.com/xxklusivenana/MAD_project2/commit/f948497c6e6e0c4e499089b523d31e69b4c0abdc - [updated authentication logic, account creation, and did backend testing]
- https://github.com/xxklusivenana/MAD_project2/commit/e958b94a1193e19579cd65cecdb4ec42833af97d - [merge and updater auth_gate, auth, and login_page]
- https://github.com/xxklusivenana/MAD_project2/commit/87a46b8d7cd2d0034f04c49b80e517646d055577 - [finished setting page, added global app theme, update firestore rules and main.dart, added testing screenshots]
- https://github.com/xxklusivenana/MAD_project2/commit/fdefe823a19cebb690ee82bc5c864bfcb76bf62d - [added ai driver logic, assignments and location, order history screen, and live order status implementation. updated firestore rules, checkout_service, and added driver assignment scanarios]

2. Iyana Halliburton<br>
**Primary ownership: interface, customer experience, and presentation flow**

- UI design and wireframes
- Restaurant and menu browsing experience
- Menu item details
- Cart and checkout experience
- Live order experience
- Restaurant and driver screens
- Notifications and user-facing status feedback
- Project documentation and demo preparation

**Supporting commits / pull requests:**
- UI design and wireframes -
](https://docs.google.com/document/d/1L288AyaAi6Yr1zYnetRi9sCXsYbzaCfvYQevI1f3Pg8/edit?usp=sharing)
- Restaurant and menu browsing experience -
https://github.com/xxklusivenana/MAD_project2/commit/33c6313
https://github.com/xxklusivenana/MAD_project2/commit/b1c2f2b
https://github.com/xxklusivenana/MAD_project2/commit/47f3b4b
- Menu item details -
https://github.com/xxklusivenana/MAD_project2/commit/a8e32e6
https://github.com/xxklusivenana/MAD_project2/commit/1d66248
- Cart and checkout experience -
https://github.com/xxklusivenana/MAD_project2/commit/1d66248
https://github.com/xxklusivenana/MAD_project2/commit/65335d2
- Live order experience -
https://github.com/xxklusivenana/MAD_project2/commit/1d66248
https://github.com/xxklusivenana/MAD_project2/commit/2824f36
- Restaurant and driver screens -
https://github.com/xxklusivenana/MAD_project2/commit/7430947
https://github.com/xxklusivenana/MAD_project2/commit/c9465ef
https://github.com/xxklusivenana/MAD_project2/commit/9aac01f
- Notifications and user-facing status feedback -
https://github.com/xxklusivenana/MAD_project2/commit/324891e
https://github.com/xxklusivenana/MAD_project2/commit/1d66248 
- Project documentation and demo preparation - 
https://github.com/xxklusivenana/MAD_project2/commit/8114cbf 
https://github.com/xxklusivenana/MAD_project2/commit/568172d 





## Links
**Presentation:** https://docs.google.com/presentation/d/1LzEUdMtJ8UzoO8Q4LOj6MlgTAPik8L45TUtzQ4sFZC8/edit?usp=sharing <br>
**Demo:** 
- Access in drive: https://drive.google.com/file/d/1IvPALGCuoczo2QBtC6M3in_3hS7VP_1k/view?usp=sharing
- Access in youtube: https://youtu.be/SNu0EagCey4
**Apk:** https://drive.google.com/drive/folders/1Ge4xRclIzV9ubjQ49Hk2FhPL0kDM0kiG?usp=sharing
