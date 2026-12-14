# Firestore Database Collections and Fields
## Users
The application will have 3 viable user profiles<br>
1. Customer<br>
*   Document ID: com.example.food_runner<br>
2. Driver<br>
    Document ID: JZA4kyQ7x4MH54uqfSwx<br>
3. Restaurant<br>
    Document ID: ytTv8iK8OKfwWj0l8JxJ<br>

**Fields**
*   displayName: string
*   role: string
*   requestedRole: string
*   email: string
*   createdAt: timestamp
*   accountStatus: string (active, pending, pending role change, rejected)
<br>
RestaurantOwner has additional field called restaurantId: string, it will point to the Restaurant document id<br>

## Reviews
Document ID: reviews_001<br>
**Fields**
*   comment: string
*   customerUid: string
*   rating: int
*   updatedAt: timestamp

## Restaurants
Document ID: G94PCtLO8s42gxCtNi0q<br>
**Fields**
*   name: string
*   ownerUid: string
*   category: string
*   isOpen: boolean
*   defaultEtaMinutes: int
*   defaultPrepMinutes: int
*   imageUrl: string
*   location: map
    1. longitude: double
    2. latitude: double
<br>
There is a separate subcollection to store menu items<br>
Document ID: menu_001<br>

**Fields**
*   name: string
*   category: string
*   isAvailable: boolean
*   imageUrl: string
*   price: double

## Orders
Document ID: orders_001<br>
**Fields**
*   createdAt: timestamp
*   customerUid: string
*   deliveryAddress: string
*   deliveryLocation: map
    1. longitude: double
    2. latitude: double
*   driverUid: string
*   items: array
*   prepTime: int64
*   restaurantId: string
*   restaurantName: string
*   status: string
*   total: double
*   updatedAt: timestamp

## Driver Profiles
Document ID: JZA4kyQ7x4MH54uqfSwx<br>
**Fields**
*   driverUid: string
*   capacity: int
*   currentLoad: int
*   isAvailable: boolean
*   lastUpdated: timestamp
*   location: map
    1. longitude: double
    2. latitude: double
*   preferedLocation: map
    1. longitude: double
    2. latitude: double
*   preferredRadiusMiles: int
## Assignments
Document ID: assignments_001<br>
**Fields**
*   orderId: string
*   driverUid: string