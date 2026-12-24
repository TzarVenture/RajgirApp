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
  static const String notificationsAdminFeed = 'notifications/admin-feed';
  static const String notificationsAdminFeedReadAll =
      'notifications/admin-feed/read-all';

  // Admin Console (/admin/*)
  static const String adminOverview = 'admin/overview';
  static const String adminUsers = 'admin/users';
  static String adminUserById(String id) => 'admin/users/$id';
  static String adminUserStatus(String id) => 'admin/users/$id/status';
  static const String adminEvents = 'admin/events';
  static String adminEventById(String id) => 'admin/events/$id';
  static const String adminAppealsSummary = 'admin/appeals/summary';
  static const String adminRunnerAppeals = 'admin/runner-appeals';
  static String adminReviewRunnerAppeal(String id) =>
      'admin/runner-appeals/$id/review';
  static const String adminVolunteerAppeals = 'admin/volunteer-appeals';
  static const String adminQuotaAppeals = 'admin/quota-appeals';
  static String adminReviewQuotaAppeal(String type, String id) =>
      'admin/quota-appeals/$type/$id/review';
  static const String adminApplications = 'admin/applications';
  static String adminReviewApplication(String type, String id) =>
      'admin/applications/$type/$id/review';
  static String adminReviewInfluencer(String id) =>
      'admin/influencers/$id/review';
  static const String adminPayments = 'admin/payments';
  static String adminPaymentStatus(String id) => 'admin/payments/$id/status';
  static const String adminSupport = 'admin/support';
  static String adminSupportById(String id) => 'admin/support/$id';
  static const String adminNotifications = 'admin/notifications';
  static String adminSendNotification(String id) =>
      'admin/notifications/$id/send';
  static const String adminAuditLogs = 'admin/audit-logs';
  static const String adminSettings = 'admin/settings';
  static const String adminCommunities = 'admin/communities';
  static const String adminCommunityQuotaAppeals =
      'admin/communities/quota-appeals';
  static String adminReviewCommunityQuotaAppeal(String userId) =>
      'admin/communities/quota-appeals/$userId/review';
  static String adminReviewCommunityLimitAppeal(String id) =>
      'admin/communities/$id/limit-appeal/review';
  static String adminFreezeCommunity(String id) =>
      'admin/communities/$id/freeze';
  static String adminUnfreezeCommunity(String id) =>
      'admin/communities/$id/unfreeze';
  static String adminDeleteCommunity(String id) =>
      'admin/communities/$id/delete';
  static const String adminChatReports = 'admin/chat-reports';
  static String adminResolveChatReport(String id) =>
      'admin/chat-reports/$id/resolve';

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

  // Admin: Sponsors, Vendors/Stalls, Tourism
  static const String adminSponsorSubmissions = 'admin/sponsor-submissions';
  static String adminReviewSponsorOffer(String id) =>
      'admin/sponsor-offers/$id/review';
  static String adminReviewSponsorGiveaway(String id) =>
      'admin/sponsor-giveaways/$id/review';
  static const String adminStalls = 'admin/stalls';
  static const String adminStallsRelease = 'admin/stalls/release';
  static String adminStallStatus(String id) => 'admin/stalls/$id/status';
  static String adminStallUnassign(String id) => 'admin/stalls/$id/unassign';
  static String adminStallById(String id) => 'admin/stalls/$id';
  static const String adminStallOrders = 'admin/stall-orders';
  static String adminStallOrderRefund(String id) =>
      'admin/stall-orders/$id/refund';
  static String adminVendorStall(String id) => 'admin/vendors/$id/stall';
  static String adminVendorCompliance(String id) =>
      'admin/vendors/$id/compliance';
  static const String adminTourismPackages = 'admin/tourism/packages';
  static String adminTourismPackageReview(String id) =>
      'admin/tourism/packages/$id/review';
  static String adminTourismPackageFeature(String id) =>
      'admin/tourism/packages/$id/feature';
  static const String adminTourismBookings = 'admin/tourism/bookings';
  static String adminTourismBookingCancel(String id) =>
      'admin/tourism/bookings/$id/cancel';
  static String adminTourismBookingRefunded(String id) =>
      'admin/tourism/bookings/$id/refunded';
}
