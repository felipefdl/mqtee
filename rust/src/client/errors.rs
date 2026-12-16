use std::error::Error as StdError;
use std::io;

use rustls::{CertificateError, Error as TlsError};

/// Describes a connection error for people. A failed TLS handshake surfaces from rumqttc as a rustls error
/// nested in an I/O error, whose `Display` is a `Debug` dump (`invalid peer certificate: Other(OtherError(..))`);
/// those become a sentence that says what went wrong and what to do. Other errors keep their own text.
pub(super) fn describe_connection_error(err: &(dyn StdError + 'static)) -> String {
  match find_tls_error(err) {
    Some(tls) => describe_tls_error(tls),
    None => err.to_string(),
  }
}

/// Walks the source chain, looking inside I/O errors too: `io::Error::source` skips the error it wraps.
fn find_tls_error<'a>(err: &'a (dyn StdError + 'static)) -> Option<&'a TlsError> {
  let mut current = Some(err);
  while let Some(err) = current {
    if let Some(tls) = err.downcast_ref::<TlsError>() {
      return Some(tls);
    }
    if let Some(tls) = err
      .downcast_ref::<io::Error>()
      .and_then(io::Error::get_ref)
      .and_then(|inner| inner.downcast_ref::<TlsError>())
    {
      return Some(tls);
    }
    current = err.source();
  }
  None
}

const UNTRUSTED_HINT: &str = "Add its CA certificate, or allow insecure certificates for a self-signed broker.";

fn describe_tls_error(err: &TlsError) -> String {
  match err {
    TlsError::InvalidCertificate(cert) => describe_certificate_error(cert),
    TlsError::AlertReceived(alert) => format!("TLS: the broker ended the handshake ({alert:?})."),
    other => format!("TLS handshake failed: {other}."),
  }
}

fn describe_certificate_error(err: &CertificateError) -> String {
  match err {
    CertificateError::UnknownIssuer => format!("TLS: the broker's certificate is not trusted. {UNTRUSTED_HINT}"),
    CertificateError::Other(detail) => {
      format!("TLS: the broker's certificate is not trusted ({detail}). {UNTRUSTED_HINT}")
    }
    CertificateError::Expired | CertificateError::ExpiredContext { .. } => {
      "TLS: the broker's certificate has expired.".to_string()
    }
    CertificateError::NotValidYet | CertificateError::NotValidYetContext { .. } => {
      "TLS: the broker's certificate is not valid yet.".to_string()
    }
    CertificateError::NotValidForName | CertificateError::NotValidForNameContext { .. } => {
      "TLS: the broker's certificate is not valid for this host name.".to_string()
    }
    CertificateError::Revoked => "TLS: the broker's certificate has been revoked.".to_string(),
    other => format!("TLS: the broker's certificate was rejected ({other:?})."),
  }
}

#[cfg(test)]
mod tests {
  use std::sync::Arc;

  use rustls::OtherError;

  use super::*;

  #[derive(Debug, thiserror::Error)]
  #[error("“broker.example.com” certificate is not trusted: -67843")]
  struct PlatformVerifierError;

  /// The shape rumqttc reports for a failed handshake: rustls error, inside io::Error, inside its TLS error.
  fn handshake_failure(tls: TlsError) -> rumqttc::ConnectionError {
    rumqttc::ConnectionError::Tls(rumqttc::TlsError::Io(io::Error::new(io::ErrorKind::InvalidData, tls)))
  }

  #[test]
  fn untrusted_platform_certificate_reads_as_a_sentence() {
    let err = handshake_failure(TlsError::InvalidCertificate(CertificateError::Other(OtherError(
      Arc::new(PlatformVerifierError),
    ))));
    assert_eq!(
      describe_connection_error(&err),
      "TLS: the broker's certificate is not trusted (“broker.example.com” certificate is not trusted: -67843). \
       Add its CA certificate, or allow insecure certificates for a self-signed broker."
    );
  }

  #[test]
  fn expired_certificate() {
    let err = handshake_failure(TlsError::InvalidCertificate(CertificateError::Expired));
    assert_eq!(
      describe_connection_error(&err),
      "TLS: the broker's certificate has expired."
    );
  }

  #[test]
  fn name_mismatch_on_v5_client() {
    let err = rumqttc::v5::ConnectionError::Tls(rumqttc::TlsError::Io(io::Error::new(
      io::ErrorKind::InvalidData,
      TlsError::InvalidCertificate(CertificateError::NotValidForName),
    )));
    assert_eq!(
      describe_connection_error(&err),
      "TLS: the broker's certificate is not valid for this host name."
    );
  }

  #[test]
  fn non_tls_errors_keep_their_text() {
    let err = rumqttc::ConnectionError::Io(io::Error::new(io::ErrorKind::ConnectionRefused, "Connection refused"));
    assert_eq!(describe_connection_error(&err), err.to_string());
  }
}
