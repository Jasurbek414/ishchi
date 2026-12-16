package uz.ishchi.app.security;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.security.web.header.writers.ReferrerPolicyHeaderWriter;
import org.springframework.security.web.util.matcher.AnyRequestMatcher;
import uz.ishchi.app.common.exception.ErrorResponse;
import uz.ishchi.app.config.CorsProperties;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.List;

@Configuration
@EnableWebSecurity
@EnableMethodSecurity
public class SecurityConfig {

    private final JwtAuthenticationFilter jwtAuthenticationFilter;
    private final RateLimitFilter rateLimitFilter;
    private final ObjectMapper objectMapper;
    private final CorsProperties corsProperties;

    public SecurityConfig(JwtAuthenticationFilter jwtAuthenticationFilter, RateLimitFilter rateLimitFilter,
                           ObjectMapper objectMapper, CorsProperties corsProperties) {
        this.jwtAuthenticationFilter = jwtAuthenticationFilter;
        this.rateLimitFilter = rateLimitFilter;
        this.objectMapper = objectMapper;
        this.corsProperties = corsProperties;
    }

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder();
    }

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http
                .csrf(csrf -> csrf.disable())
                .cors(cors -> cors.configurationSource(corsConfigurationSource()))
                .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                // HSTS on every response: the backend only ever sees plain HTTP from the tunnel, so
                // Spring's default (only on requests it believes are secure) would never send it.
                // Six months, no subdomains: long enough to matter, narrow enough to undo.
                .headers(headers -> headers
                        .httpStrictTransportSecurity(hsts -> hsts
                                .requestMatcher(AnyRequestMatcher.INSTANCE)
                                .maxAgeInSeconds(15_552_000)
                                .includeSubDomains(false))
                        .referrerPolicy(ref -> ref.policy(ReferrerPolicyHeaderWriter.ReferrerPolicy.SAME_ORIGIN))
                        .frameOptions(frame -> frame.disable()))
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/uploads/kyc-private/**", "/uploads/.kyc-private/**").denyAll()
                        .requestMatchers(
                                "/api/auth/**",
                                "/api/tma/**",
                                "/api/regions/**",
                                "/api/professions/**",
                                "/api/app-settings/**",
                                "/api/landing/**",
                                "/api/profile/avatar/presets",
                                "/api/telegram/webhook", "/api/telegram/webhook/**",
                                "/api/telephony/webhook", "/api/telephony/webhook/**",
                                "/uploads/**",
                                "/swagger-ui/**", "/v3/api-docs/**", "/swagger-ui.html",
                                "/actuator/health", "/actuator/info",
                                "/admin", "/admin/**",
                                "/tma", "/tma/**",
                                "/", "/index.html", "/favicon.ico", "/assets/**", "/vite.svg", "/privacy.html", "/privacy",
                                "/sitemap.xml", "/robots.txt",
                                "/vakansiyalar", "/ish-bor", "/ustalar", "/xodimlar",
                                "/kasb/**", "/hudud/**", "/ish/**"
                        ).permitAll()
                        // Reading banners stays public; the view/click counters do not, because
                        // anonymous POSTs let anyone inflate a banner's statistics at will.
                        .requestMatchers(HttpMethod.GET, "/api/promo-banners", "/api/promo-banners/**").permitAll()
                        .requestMatchers("/api/operator/**").hasAnyRole("ADMIN", "OPERATOR")
                        .requestMatchers(HttpMethod.GET, "/api/admin/settings").hasAnyRole("ADMIN", "OPERATOR")
                        .requestMatchers("/api/admin/map/**").hasAnyRole("ADMIN", "OPERATOR")
                        .requestMatchers("/api/admin/stats").hasAnyRole("ADMIN", "OPERATOR")
                        .requestMatchers("/api/admin/**").hasRole("ADMIN")
                        .anyRequest().authenticated()
                )
                .exceptionHandling(ex -> ex
                        .authenticationEntryPoint((request, response, authException) ->
                                writeJsonError(response, 401, "Unauthorized", "Tizimga kirish talab qilinadi"))
                        .accessDeniedHandler((request, response, accessDeniedException) ->
                                writeJsonError(response, 403, "Forbidden", "Ruxsat berilmagan"))
                )
                .addFilterBefore(jwtAuthenticationFilter, UsernamePasswordAuthenticationFilter.class)
                // Ahead of the JWT filter so unauthenticated floods are dropped before any DB work.
                // Must come after it: a custom filter can only be an anchor once it is registered.
                .addFilterBefore(rateLimitFilter, JwtAuthenticationFilter.class);

        return http.build();
    }

    private void writeJsonError(jakarta.servlet.http.HttpServletResponse response, int status, String error, String message)
            throws java.io.IOException {
        response.setStatus(status);
        response.setContentType(MediaType.APPLICATION_JSON_VALUE);
        objectMapper.writeValue(response.getWriter(), ErrorResponse.of(status, error, message));
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration configuration = new CorsConfiguration();
        configuration.setAllowedOriginPatterns(corsProperties.originPatterns());
        configuration.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        configuration.setAllowedHeaders(List.of("*"));
        configuration.setAllowCredentials(false);
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/**", configuration);
        return source;
    }
}
