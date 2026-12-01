package ec.gob.firmadigital.servicio;

import java.security.Security;
import jakarta.annotation.PostConstruct; // Use javax.* if running Payara Micro 5
import jakarta.ejb.Singleton;
import jakarta.ejb.Startup;
import org.bouncycastle.jce.provider.BouncyCastleProvider;

@Singleton
@Startup
public class SecurityProviderInitializer {

    @PostConstruct
    public void init() {
        if (Security.getProvider(BouncyCastleProvider.PROVIDER_NAME) == null) {
            Security.addProvider(new BouncyCastleProvider());
        }
    }
}