# The Food Runner — Architecture and Engineering Record

The Food Runner is a Flutter/Dart food delivery application with three user roles:

- **Customer:** discovers restaurants, browses menus, places orders, and tracks delivery.
- **Restaurant:** receives customer orders and manages preparation and order status.
- **Driver:** views eligible deliveries, claims assignments, and completes deliveries.

The system uses Firebase Authentication for identity, Cloud Firestore for application data, and Cloud Functions for critical operations that require trusted validation or atomic updates.

## Goals

1. Keep the three role-specific experiences within one application.
2. Synchronize order changes between authorized participants.
3. Enforce permissions at the backend and database layers, not only in the UI.
4. Prevent duplicate or competing driver claims.
5. Calculate order totals and validate critical state changes using trusted server-side logic.
6. Make driver assignment deterministic and explainable so its behavior can be tested.

## Diagram

```mermaid
flowchart TD
    subgraph Client["Flutter Client"]
        C[Customer Experience]
        R[Restaurant Experience]
        D[Driver Experience]
        S[Flutter Services and Models]
        C --> S
        R --> S
        D --> S
    end

    subgraph Firebase["Firebase Backend"]
        AUTH[Firebase Authentication]
        DB[(Cloud Firestore)]
        CF[Cloud Functions]
        STORAGE[Firebase Storage]
        FCM[Firebase Cloud Messaging]
        RC[Remote Config]
        ANALYTICS[Analytics]
        CRASH[Crashlytics]
    end

    S --> AUTH
    S --> DB
    S --> CF
    S --> STORAGE
    S --> FCM
    S --> RC
    S --> ANALYTICS
    S --> CRASH

    CF --> DB
    DB --> S
```

## Technology and Service Responsibilities

| Component | Responsibility |
|---|---|
| Flutter / Dart | Screens, navigation, user interaction, client-side validation, and service calls |
| Firebase Authentication | Identifies the signed-in user |
| Cloud Firestore | Stores user profiles, restaurants, menus, driver profiles, orders, assignments, and reviews |
| Cloud Functions | Performs trusted order creation, driver claiming, and order status changes |
| Firebase Storage | Stores application media where configured |
| Firebase Cloud Messaging | Supports push notifications where configured |
| Firebase Remote Config | Supports remote configuration where configured |
| Firebase Analytics | Supports application event measurement where configured |
| Firebase Crashlytics | Supports crash reporting where configured |

## Data Model

The main Firestore data areas are:

| Collection / path | Purpose | Important access consideration |
|-------------------|---------|----------------------------|
| `users/{userId}` | User profile and role information | A user should not be able to change their own role without trusted authorization |
| `restaurants/{restaurantId}` | Restaurant profile and operational information | Restaurant owners/staff should only manage their authorized restaurant |
| `restaurants/{restaurantId}/menuItems/{itemId}` | Restaurant menu items, categories, availability, and pricing | Menu data should be readable by customers; writes should be restricted to authorized restaurant accounts |
| `driverProfiles/{driverId}` | Driver availability, capacity, and location-related information | Driver location and private profile information require restricted access |
| `orders/{orderId}` | Customer order, restaurant, items, total, and status | Access should be limited to the customer and relevant restaurant/assigned driver |
| `assignments/{assignmentId}` | Driver-to-order assignment information | Only authorized participants and trusted backend operations should access or change assignment data |
| `reviews/{reviewId}` | Review associated with a completed order | Enforce eligibility, ownership, and one-review-per-order behavior |

## Account Registration

User creates account -> Firebase Authentication generates UID -> Flutter creates user profile in Firestore -> Account status and role are assigned.<br>

Once an account type is selected during creation, it is locked in and can only be changed after admin approval. If a user wants to change their account type, they select a different role through the account settings dropdown. This creates a role-change request in Firestore and changes the account status to pending_role_change. The requested role is stored separately from the user's current role. The user's existing permissions remain tied to their current role until an administrator reviews the request.<br>

## Order Status
```mermaid
flowchart TD
    A([Order Placed]) --> B[Customer submits order]
    B --> C[Restaurant accepts order]
    C --> D[Restaurant prepares food]
    D --> E[Food ready for pickup]
    E --> F[Driver assignment logic selects a driver]
    F --> G[Driver picks up order]
    G --> H[Driver delivers order]
    H --> I([Order Delivered])
```

## Driver WorkfLow
```mermaid
flowchart TD
    A["Assignment Received<br/>Driver receives an order assignment"] --> B["Assignment Accepted<br/>Driver accepts the assignment"]
    B --> C["Current Load Increases<br/>currentLoad + 1"]
    C --> D["Order Picked Up<br/>Driver collects the order"]
    D --> E["On the Way<br/>Driver begins delivery"]
    E --> F["Order Delivered<br/>Driver marks the order as delivered"]
    F --> G["Current Load Decreases<br/>currentLoad - 1"]
    G --> H(["Assignment Complete"])
```