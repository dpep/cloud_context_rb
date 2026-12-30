## Unreleased
- Requires Ruby 3.3 or newer.
- Setting a key that can't be serialized, such as invalid UTF-8, fails fast.
- Symbol values are stringified, like keys, instead of raising an `ArgumentError`. ([#24](https://github.com/dpep/cloud_context_rb/issues/24))
- Report malformed HTTP headers as a `malformed.cloud_context` event through `ActiveSupport::Notifications`, or as a warning without ActiveSupport. This covers anything that isn't a valid JSON object, such as `null` or invalid UTF-8. ([#47](https://github.com/dpep/cloud_context_rb/pull/47), thanks [@huuufu](https://github.com/huuufu)!)
- Sidekiq jobs with malformed context still run, and report it like a malformed header, instead of failing.
- Each integration can be required on its own, eg. `gem 'cloud_context', require: 'cloud_context/sidekiq'`.

###  v0.0.1  (2021-11-07)
-

