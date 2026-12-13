const { onCall, HttpsError } = require("firebase-functions/v2/https");

const { initializeApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const {
  getFirestore,
  FieldValue
} = require("firebase-admin/firestore");

// connect cloud functions to firebase
initializeApp();

const db = getFirestore();
const auth = getAuth();

const VALID_ROLES = ["customer", "driver", "restaurant"];

// Make sure the user is signed in.
function requireSignedIn(request) {
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "You must be signed in."
    );
  }

  return request.auth.uid;
}

// Only administrators can approve or reject accounts.
function requireAdmin(request) {
  if (!request.auth || request.auth.token.admin !== true) {
    throw new HttpsError(
      "permission-denied",
      "Administrator access is required."
    );
  }
}

// Check that the selected role is supported.
function checkRole(role) {
  if (!VALID_ROLES.includes(role)) {
    throw new HttpsError(
      "invalid-argument",
      "Choose customer, driver, or restaurant."
    );
  }
}

// Check that the restaurant exists and is not owned by another user.
async function checkRestaurant(restaurantId, uid) {
  if (
    typeof restaurantId !== "string" ||
    restaurantId.trim() === ""
  ) {
    throw new HttpsError(
      "invalid-argument",
      "A restaurant must be selected for a restaurant account."
    );
  }

  const restaurantRef = db.collection("restaurants").doc(restaurantId);
  const restaurantSnap = await restaurantRef.get();

  if (!restaurantSnap.exists) {
    throw new HttpsError(
      "not-found",
      "The selected restaurant doesn't exist."
    );
  }

  const ownerUid = restaurantSnap.data().ownerUid;

  if (ownerUid && ownerUid !== uid) {
    throw new HttpsError(
      "already-exists",
      "This restaurant already has an owner."
    );
  }

  return restaurantRef;
}

// create user profile
exports.createUserProfile = onCall(async (request) => {
  const uid = requireSignedIn(request);

  const displayName = request.data.displayName;
  const selectedRole = request.data.selectedRole;
  const restaurantId = request.data.restaurantId;

  checkRole(selectedRole);

  if (
    typeof displayName !== "string" ||
    displayName.trim() === ""
  ) {
    throw new HttpsError(
      "invalid-argument",
      "A display name is required."
    );
  }

  let restaurantRef = null;

  if (selectedRole === "restaurant") {
    restaurantRef = await checkRestaurant(restaurantId, uid);
  }

  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();

  // don't overwrite an existing profile
  if (userSnap.exists) {
    throw new HttpsError(
      "already-exists",
      "A user profile already exists."
    );
  }

  // get email from Firebase Authentication
  const authUser = await auth.getUser(uid);

  const profile = {
    displayName: displayName.trim(),
    email: authUser.email || "",
    role: selectedRole,
    accountStatus: "pending",
    requestedRole: null,
    createdAt: FieldValue.serverTimestamp()
  };

  if (selectedRole === "restaurant") {
    profile.restaurantId = restaurantRef.id;
  }

  await userRef.set(profile);

  return {
    success: true,
    message: "Profile created. Waiting for admin approval."
  };
});

// request a role change
exports.requestRoleChange = onCall(async (request) => {
  const uid = requireSignedIn(request);

  const requestedRole = request.data.requestedRole;
  const restaurantId = request.data.restaurantId;

  checkRole(requestedRole);

  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();

  if (!userSnap.exists) {
    throw new HttpsError(
      "not-found",
      "Your user profile could not be found."
    );
  }

  const user = userSnap.data();

  // Only active users can request a role change
  if (user.accountStatus !== "active") {
    throw new HttpsError(
      "failed-precondition",
      "Your account must be active to request a role change."
    );
  }

  if (user.role === requestedRole) {
    throw new HttpsError(
      "failed-precondition",
      "You already have this account type."
    );
  }

  const updates = {
    requestedRole: requestedRole,
    accountStatus: "pending_role_change",
    roleChangeRequestedAt: FieldValue.serverTimestamp()
  };

  if (requestedRole === "restaurant") {
    const restaurantRef = await checkRestaurant(restaurantId, uid);

    updates.requestedRestaurantId = restaurantRef.id;
  }

  // remove old restaurant requests when switching roles
  else {
    updates.requestedRestaurantId = FieldValue.delete();
  }

  await userRef.update(updates);

  return {
    success: true,
    message: "Your role change request was submitted."
  };
});

// admin only, reject or approve user change
exports.approveUserRole = onCall(async (request) => {
  requireAdmin(request);

  const uid = request.data.uid;
  const approve = request.data.approve;

  if (typeof uid !== "string" || uid.trim() === "") {
    throw new HttpsError(
      "invalid-argument",
      "A user UID is required."
    );
  }

  if (typeof approve !== "boolean") {
    throw new HttpsError(
      "invalid-argument",
      "Choose whether to approve or reject the request."
    );
  }

  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();

  if (!userSnap.exists) {
    throw new HttpsError(
      "not-found",
      "The user profile doesn't exist."
    );
  }

  const user = userSnap.data();

  const isRoleChange = user.accountStatus === "pending_role_change";
  const isNewSignup = user.accountStatus === "pending";

  if (!isRoleChange && !isNewSignup) {
    throw new HttpsError(
      "failed-precondition",
      "This account has no pending request."
    );
  }

  const targetRole = isRoleChange
    ? user.requestedRole
    : user.role;

  checkRole(targetRole);

  // Reject request
  if (!approve) {
    const updates = {
      requestedRole: FieldValue.delete(),
      requestedRestaurantId: FieldValue.delete(),
      roleChangeRequestedAt: FieldValue.delete(),

      accountStatus: isRoleChange ? "active" : "rejected"
    };

    await userRef.update(updates);

    return {
      success: true,
      message: isRoleChange
        ? "Role change rejected. Existing role was kept."
        : "New account registration rejected."
    };
  }

  // Approve request
  let newRestaurantRef = null;

  if (targetRole === "restaurant") {
    const targetRestaurantId = isRoleChange
      ? user.requestedRestaurantId
      : user.restaurantId;

    newRestaurantRef = await checkRestaurant(targetRestaurantId, uid);
  }

  // user and restaurant ownership are updated together
  await db.runTransaction(async (transaction) => {
    const freshUserSnap = await transaction.get(userRef);

    if (!freshUserSnap.exists) {
      throw new HttpsError(
        "not-found",
        "The user profile no longer exists."
      );
    }

    const freshUser = freshUserSnap.data();

    const stillPending =
      freshUser.accountStatus === "pending" ||
      freshUser.accountStatus === "pending_role_change";

    if (!stillPending) {
      throw new HttpsError(
        "failed-precondition",
        "This request is no longer pending."
      );
    }

    let oldRestaurantRef = null;

    // If the user is leaving a restaurant role, release the old link
    if (
      freshUser.role === "restaurant" &&
      freshUser.restaurantId &&
      (
        targetRole !== "restaurant" ||
        freshUser.restaurantId !== newRestaurantRef?.id
      )
    ) {
      oldRestaurantRef = db
        .collection("restaurants")
        .doc(freshUser.restaurantId);
    }

    // Read restaurant documents before writing
    let newRestaurantSnap = null;

    if (newRestaurantRef) {
      newRestaurantSnap = await transaction.get(newRestaurantRef);

      if (!newRestaurantSnap.exists) {
        throw new HttpsError(
          "not-found",
          "The selected restaurant no longer exists."
        );
      }

      const ownerUid = newRestaurantSnap.data().ownerUid;

      if (ownerUid && ownerUid !== uid) {
        throw new HttpsError(
          "already-exists",
          "This restaurant already has an owner."
        );
      }
    }

    let oldRestaurantSnap = null;

    if (oldRestaurantRef) {
      oldRestaurantSnap = await transaction.get(oldRestaurantRef);
    }

    // Update user's approved role
    const userUpdates = {
      role: targetRole,
      accountStatus: "active",
      requestedRole: FieldValue.delete(),
      requestedRestaurantId: FieldValue.delete(),
      roleChangeRequestedAt: FieldValue.delete()
    };

    if (targetRole === "restaurant") {
      userUpdates.restaurantId = newRestaurantRef.id;
    } else {
      // restaurant IDs should only tie to restaurant accounts
      userUpdates.restaurantId = FieldValue.delete();
    }

    transaction.update(userRef, userUpdates);

    // Link restaurant to the user
    if (newRestaurantRef) {
      transaction.update(newRestaurantRef, {
        ownerUid: uid
      });
    }

    // remove the old ownership link after changing roles
    if (
      oldRestaurantRef &&
      oldRestaurantSnap &&
      oldRestaurantSnap.exists &&
      oldRestaurantSnap.data().ownerUid === uid
    ) {
      transaction.update(oldRestaurantRef, {
        ownerUid: FieldValue.delete()
      });
    }
  });

  // create driver profile when driver is approved
  if (targetRole === "driver") {
    const driverRef = db.collection("driverProfiles").doc(uid);
    const driverSnap = await driverRef.get();

    if (!driverSnap.exists) {
      await driverRef.set({
        driverUid: uid,
        capacity: 3,
        currentLoad: 0,
        isAvailable: false,
        lastUpdated: FieldValue.serverTimestamp(),

        location: { // updates with driver's real location
          latitude: 0,
          longitude: 0
        }
      });
    }
  }

  return {
    success: true,
    message: "Account approved successfully."
  };
});