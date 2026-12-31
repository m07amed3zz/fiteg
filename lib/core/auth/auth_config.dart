/// Single place for the Google sign-in configuration.
///
/// Credential Manager needs two OAuth clients from the same Google Cloud
/// project, and both IDs live here and nowhere else:
///
/// 1. [kGoogleAndroidClientId] - type **Android**, bound to package
///    `com.fiteg.fiteg` plus the signing SHA-1. Android itself uses the package
///    and certificate to match the app, so the app never sends this value; it
///    is kept here as the record of what was registered, and shown on the
///    account screen diagnostics.
/// 2. [kGoogleServerClientId] - type **Web application**. This is the value
///    passed to `GetGoogleIdOption.setServerClientId`, and it is the audience
///    of the ID token that Supabase verifies. A Web client has no SHA-1.
///
/// Until both are filled in, the account screen reports that sign-in is not
/// configured yet instead of opening a broken sheet.
const String kGoogleAndroidClientId =
    '929443962715-g3q4m4mrt98co9evlb16kic6gpuf5j49.apps.googleusercontent.com';

const String kGoogleServerClientId =
    '929443962715-ahafn5ge03nqej0sbql0ftcrr7me6cpn.apps.googleusercontent.com';
