# Temporary protection of the admin pages, until accounts exist (phase 3): one password, kept in the credentials
# (admin.password), sent by the page in a header. Without a password in the credentials, nobody gets in.
module AdminAccess
  HEADER = "X-Admin-Password".freeze
  # Requests sending the password, right or wrong, per minute and IP address: plenty to open the page and refresh it.
  ATTEMPTS_PER_MINUTE = 10

  module_function

  # Constant-time comparison, so that the answer time says nothing about the password.
  def granted?(given, password: Rails.application.credentials.dig(:admin, :password))
    password.present? && given.present? && ActiveSupport::SecurityUtils.secure_compare(given.to_s, password.to_s)
  end
end
