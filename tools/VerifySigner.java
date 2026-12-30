import java.nio.file.*;
import java.security.*;
import java.util.Arrays;
import java.util.HexFormat;

// Run from the project root with JDK 17+. No keys are created or exported.
class VerifySigner {
    public static void main(String[] args) {
        char[] password = null;
        try {
            var file = Path.of(System.getenv("TRIAL_STORE"));
            if (!file.isAbsolute() || !Files.isRegularFile(file)) throw new SecurityException();
            password = System.getenv("TRIAL_PASSWORD").toCharArray();
            if (password.length == 0) throw new SecurityException();
            var store = KeyStore.getInstance(file.toFile(), password);
            var cert = store.getCertificate("chutki");
            var digest = MessageDigest.getInstance("SHA-256").digest(cert.getEncoded());
            var expected = Files.readString(Path.of("tools/signer.sha256")).strip();
            if (!HexFormat.of().formatHex(digest).equals(expected)) throw new SecurityException();
            var key = (PrivateKey)store.getKey("chutki", password);
            var proof = Signature.getInstance(switch (key.getAlgorithm()) {
                case "RSA" -> "SHA256withRSA";
                case "EC" -> "SHA256withECDSA";
                default -> throw new SecurityException();
            });
            byte[] challenge = new byte[32];
            new SecureRandom().nextBytes(challenge);
            proof.initSign(key);
            proof.update(challenge);
            byte[] signature = proof.sign();
            proof.initVerify(cert);
            proof.update(challenge);
            if (!proof.verify(signature)) throw new SecurityException();
            System.out.println("Original certificate and signing challenge verified.");
        } catch (Exception failure) {
            System.err.println("Signer verification failed. Check the original keystore, alias, credentials and pin.");
            System.exit(1);
        } finally {
            if (password != null) Arrays.fill(password, '\0');
        }
    }
}
