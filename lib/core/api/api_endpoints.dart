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
  static const String runnerChooseRace = 'runners/choose-race';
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
  static String groupRunnerById(String runnerUserId) => 'groups/runners/$runnerUserId';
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
  static String communityJoinRequests(String id) => 'communities/$id/join-requests';
  static String communityApproveRequest(String reqId) => 'communities/join-requests/$reqId/approve';
  static String communityRejectRequest(String reqId) => 'communities/join-requests/$reqId/reject';
  static String communityLeave(String id) => 'communities/$id/leave';
  static String communityMembers(String id) => 'communities/$id/members';
  static String communityRemoveMember(String id, String userId) => 'communities/$id/members/$userId';
  static String communityById(String id) => 'communities/$id';
  static const String chatTicket = 'chat/ticket';
  static const String chatChannels = 'chat/channels';
  static const String chatUnread = 'chat/unread';
  static const String chatDirect = 'chat/direct';
  static const String chatPeople = 'chat/people';
  static const String chatBlocks = 'chat/blocks';
  static String chatUnblock(String userId) => 'chat/blocks/$userId';
  static String chatMessages(String channelId) => 'chat/channels/$channelId/messages';
  static String chatClear(String channelId) => 'chat/channels/$channelId/clear';
  static String chatReport(String channelId) => 'chat/channels/$channelId/report';
  static const String chatRead = 'chat/read';
}
