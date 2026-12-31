/// Backend API Endpoints (target NestJS /api/v1)
class ApiEndpoints {
  // Health & Public Events
  static const String health = 'health';
  static const String publicEvents = 'events';

  // Auth
  static const String authConfig = 'auth/config';
  static const String authSignup = 'auth/signup';
  static const String authCheckAvailability = 'auth/check-availability';
  static const String authLogin = 'auth/login';
  static const String authRefresh = 'auth/refresh';
  static const String authLogout = 'auth/logout';
  static const String authMe = 'auth/me';
  static const String authResendVerification = 'auth/resend-verification';
  static const String authVerifyEmail = 'auth/verify-email';
  static const String authForgotPassword = 'auth/forgot-password';
  static const String authResetPassword = 'auth/reset-password';
  static const String authChangePassword = 'auth/change-password';
  static const String authDeleteAccount = 'auth/account';

  // Runners
  static const String runnerRegister = 'runners/register';
  static const String runnerMe = 'runners/me';
  static const String runnerChooseRace = 'runners/me/race';
  static const String runnerCheckout = 'runners/me/checkout';
  static const String contentEvent = 'content/event';
  static const String raceDayMe = 'race-day/me';
  static const String raceDayCheckIn = 'race-day/me/check-in';
  static const String runnerRevokeRace = 'runners/me/revoke-race';
  static const String runnerMyAppeals = 'runners/me/appeals';
  static const String runnerUpdateMedical = 'runners/me/medical';
  static const String runnerUpdateProfile = 'runners/me/profile';
  static String runnerDetails(String regNumber) => 'runners/$regNumber';

  // Volunteers
  static const String volunteerRegister = 'volunteers/register';
  static const String volunteerMe = 'volunteers/me';
  static const String volunteerCheckIn = 'volunteers/me/check-in';
  static const String volunteerCheckOut = 'volunteers/me/check-out';
  static const String volunteerStatus = 'volunteers/me/status';
  static const String volunteerChecklist = 'volunteers/me/checklist';
  static const String volunteerIncidents = 'volunteers/me/incidents';
  static const String volunteerReappeal = 'volunteers/me/reappeal';
  static const String volunteerWithdraw = 'volunteers/me/withdraw';
  static const String volunteerRejoin = 'volunteers/me/rejoin';
  static const String volunteerMessages = 'volunteers/me/messages';
  static String volunteerShiftConfirm(String id) =>
      'volunteers/me/shifts/$id/confirm';
  static String volunteerShiftDecline(String id) =>
      'volunteers/me/shifts/$id/decline';

  // Influencers
  static const String influencerRegister = 'influencers/register';

  // Registrations (Group / Partner)
  static const String registrationMe = 'registrations/me';
  static const String registerTeam = 'registrations/team';
  static const String registerCorporate = 'registrations/corporate';
  static const String registerSchool = 'registrations/school';
  static const String registerSponsor = 'registrations/sponsor';
  static const String registerVendor = 'registrations/vendor';
  static const String registerTourism = 'registrations/tourism';

  // Group / Partner portals
  static const String groupDashboard = 'groups/dashboard';
  static const String groupRunners = 'groups/runners';
  static const String groupRunnersBulk = 'groups/runners/bulk';
  static String groupRunnerById(String runnerUserId) =>
      'groups/runners/$runnerUserId';
  static const String groupQuotaAppeal = 'groups/quota-appeal';
  static const String groupProfile = 'groups/profile';
  static const String partnerDashboard = 'partners/dashboard';
  static const String partnerProfile = 'partners/profile';

  // Payments (Razorpay)
  static const String paymentsRunnerOrder = 'payments/runner/order';
  static const String paymentsRunnerVerify = 'payments/runner/verify';

  // Support Tickets
  static const String supportTickets = 'support/tickets';
  static const String supportTicketsMe = 'support/tickets/me';

  // Communities & Chat
  static const String communities = 'communities';
  static const String communitiesMine = 'communities/mine';
  static const String communitiesRoster = 'communities/roster';
  static const String communitiesQuota = 'communities/quota';
  static const String communitiesQuotaAppeal = 'communities/quota/appeal';
  static String communityEligibleRunners(String id) =>
      'communities/$id/eligible-runners';
  static String communityLimitAppeal(String id) =>
      'communities/$id/limit-appeal';
  static String communityJoinRequests(String id) =>
      'communities/$id/join-requests';
  static String communityApproveRequest(String reqId) =>
      'communities/join-requests/$reqId/approve';
  static String communityRejectRequest(String reqId) =>
      'communities/join-requests/$reqId/reject';
  static String communityLeave(String id) => 'communities/$id/leave';
  static String communityMembers(String id) => 'communities/$id/members';
  static String communityRemoveMember(String id, String userId) =>
      'communities/$id/members/$userId';
  static String communityById(String id) => 'communities/$id';
  static const String chatTicket = 'chat/ticket';
  static const String chatChannels = 'chat/channels';
  static const String chatUnread = 'chat/unread';
  static const String chatDirect = 'chat/direct';
  static const String chatPeople = 'chat/people';
  static const String chatBlocks = 'chat/blocks';
  static String chatUnblock(String userId) => 'chat/blocks/$userId';
  static String chatMessages(String channelId) =>
      'chat/channels/$channelId/messages';
  static String chatClear(String channelId) => 'chat/channels/$channelId/clear';
  static String chatReport(String channelId) =>
      'chat/channels/$channelId/report';
  static const String chatRead = 'chat/read';
  static String chatMessageById(String id) => 'chat/messages/$id';

  // Notifications
  static const String notificationsMe = 'notifications/me';
  static const String notificationsReadAll = 'notifications/read-all';
  static String notificationRead(String id) => 'notifications/$id/read';

  // User Profile Photo (Cloudflare R2)
  static const String userAvatar = 'users/me/avatar';

  // Public Content (Results & Photos)
  static const String contentResults = 'content/results';
  static const String contentMedia = 'content/media';
  static const String contentAlbums = 'content/albums';
  static String contentAlbum(String slug) =>
      'content/albums/${Uri.encodeComponent(slug)}';
  static const String contentVideos = 'content/videos';
  static const String contentPress = 'content/press';
  static String contentPressItem(String slug) =>
      'content/press/${Uri.encodeComponent(slug)}';
  static const String contentPressKit = 'content/press-kit';
  static const String contentResultsSearch = 'content/results/search';
  static String contentResultEntry(String id) => 'content/results/entry/$id';
  static String contentLeaderboard(String distance) =>
      'content/results/${Uri.encodeComponent(distance)}';
  static String contentPhotosByBib(String bib) =>
      'content/photos/by-bib/${Uri.encodeComponent(bib)}';

  // Sponsor Portal
  static const String sponsorSubmissions = 'partners/sponsor/submissions';
  static const String sponsorOffers = 'partners/sponsor/offers';
  static String sponsorOfferById(String id) => 'partners/sponsor/offers/$id';
  static const String sponsorGiveaways = 'partners/sponsor/giveaways';
  static String sponsorGiveawayById(String id) =>
      'partners/sponsor/giveaways/$id';

  // Vendor Portal & Stall Payments
  static const String vendorStalls = 'partners/vendor/stalls';
  static const String vendorOrders = 'partners/vendor/orders';
  static const String vendorFssaiDocument = 'partners/vendor/fssai-document';
  static const String paymentsVendorStallOrder = 'payments/vendor/stall-order';
  static const String paymentsVendorStallVerify =
      'payments/vendor/stall-verify';

  // Tourism Marketplace & Partner Portal
  static const String tourismPackages = 'tourism/packages';
  static String tourismPackageById(String id) => 'tourism/packages/$id';
  static const String tourismBookings = 'tourism/bookings';
  static const String tourismBookingsMe = 'tourism/bookings/me';
  static String tourismBookingCancel(String id) =>
      'tourism/bookings/$id/cancel';
  static String tourismBookingById(String id) => 'tourism/bookings/$id';
  static String tourismBookingReview(String id) =>
      'tourism/bookings/$id/review';
  static String tourismPartnerById(String id) => 'tourism/partners/$id';
  static const String tourismPartnerDetails = 'tourism/partner/details';
  static const String tourismPartnerDocuments = 'tourism/partner/documents';
  static const String tourismPartnerVerification =
      'tourism/partner/verification/request';
  static const String tourismPartnerReviews = 'tourism/partner/reviews';
  static const String paymentsTourismOrder = 'payments/tourism/order';
  static const String paymentsTourismVerify = 'payments/tourism/verify';

  static const String tourismPartnerPackages = 'tourism/partner/packages';
  static String tourismPartnerPackageById(String id) =>
      'tourism/partner/packages/$id';
  static String tourismPartnerPackageSubmit(String id) =>
      'tourism/partner/packages/$id/submit';
  static String tourismPartnerPackageWithdraw(String id) =>
      'tourism/partner/packages/$id/withdraw';
  static const String tourismPartnerBookings = 'tourism/partner/bookings';
  static String tourismPartnerBookingAccept(String id) =>
      'tourism/partner/bookings/$id/accept';
  static String tourismPartnerBookingDecline(String id) =>
      'tourism/partner/bookings/$id/decline';
  static String tourismPartnerBookingCheckIn(String id) =>
      'tourism/partner/bookings/$id/check-in';
  static String tourismPartnerBookingNoShow(String id) =>
      'tourism/partner/bookings/$id/no-show';
  static String tourismPartnerBookingCancel(String id) =>
      'tourism/partner/bookings/$id/cancel';

  // Member Feed (GET/POST/PATCH/DELETE feed)
  static const String feed = 'feed';
  static const String feedMedia = 'feed/media';
  static String feedMediaById(String id) => 'feed/media/$id';
  static String feedPost(String id) => 'feed/$id';
  static String feedLike(String id) => 'feed/$id/like';
  static String feedSave(String id) => 'feed/$id/save';
  static String feedShare(String id) => 'feed/$id/share';
  static String feedComments(String id) => 'feed/$id/comments';
  static String feedReplies(String postId, String commentId) =>
      'feed/$postId/comments/$commentId/replies';
  static String feedCommentById(String commentId) => 'feed/comments/$commentId';
  static String feedReport(String id) => 'feed/$id/report';

  // Runner Connections (RUNNER only)
  static const String connectionsSummary = 'connections/summary';
  static const String connectionsSearch = 'connections/search';
  static const String connectionsSuggestions = 'connections/suggestions';
  static const String connectionsList = 'connections/connections';
  static const String connectionsRequests = 'connections/requests';
  static const String connectionsSent = 'connections/sent';
  static const String connectionsBlocked = 'connections/blocked';
  static String connectionsRequestUser(String userId) =>
      'connections/requests/$userId';
  static String connectionsUser(String userId) => 'connections/$userId';
  static String connectionsBlockUser(String userId) =>
      'connections/$userId/block';

  // 24-hour Statuses (RUNNER only)
  static const String statuses = 'statuses';
  static String statusById(String id) => 'statuses/$id';
  static String statusView(String id) => 'statuses/$id/view';
  static String statusViewers(String id) => 'statuses/$id/viewers';
  static String statusReport(String id) => 'statuses/$id/report';

  // Influencer Referrals & Payouts (INFLUENCER only)
  static const String influencerResubmit = 'influencers/me/resubmit';
  static const String influencerReferrals = 'influencers/me/referrals';
  static const String influencerReferralRequest =
      'influencers/me/referral-request';
  static const String influencerReferralLinks = 'influencers/me/referral-links';
  static String influencerReferralLinkById(String id) =>
      'influencers/me/referral-links/$id';
  static const String influencerPayoutDetails = 'influencers/me/payout-details';
  static const String influencerPayments = 'influencers/me/payments';
}
