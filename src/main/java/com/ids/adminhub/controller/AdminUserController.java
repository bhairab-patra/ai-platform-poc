package com.ids.adminhub.controller;

import com.ids.adminhub.model.AdminUser;
import jakarta.validation.Valid;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

/**
 * AdminUserController — POC demo controller.
 *
 * Endpoints:
 *   GET    /api/v1/admin/users          — list all users
 *   GET    /api/v1/admin/users/{id}     — get user by id
 *   POST   /api/v1/admin/users          — create user
 *   PUT    /api/v1/admin/users/{id}     — update user
 *   DELETE /api/v1/admin/users/{id}     — deactivate user
 *   GET    /api/v1/admin/users/health   — used by AI pipeline health check
 *
 * This is an in-memory store (no DB) — perfect for a dev POC.
 */
@Slf4j
@RestController
@RequestMapping("/api/v1/admin/users")
public class AdminUserController {

    // -------------------------------------------------------
    // In-memory store — no database needed for this POC
    // -------------------------------------------------------
    private final Map<Long, AdminUser> store = new ConcurrentHashMap<>();
    private final AtomicLong sequence = new AtomicLong(1);

    public AdminUserController() {
        // Seed two demo users so the GET list is never empty
        store.put(1L, AdminUser.builder()
                .id(1L).name("Alice Admin").email("alice@ids.com")
                .role("SUPER_ADMIN").active(true).build());
        store.put(2L, AdminUser.builder()
                .id(2L).name("Bob Manager").email("bob@ids.com")
                .role("MANAGER").active(true).build());
        sequence.set(3);
    }

    // -------------------------------------------------------
    // GET /api/v1/admin/users
    // -------------------------------------------------------
    @GetMapping
    public ResponseEntity<List<AdminUser>> listUsers() {
        log.info("Listing all admin users. count={}", store.size());
        return ResponseEntity.ok(new ArrayList<>(store.values()));
    }

    // -------------------------------------------------------
    // GET /api/v1/admin/users/{id}
    // -------------------------------------------------------
    @GetMapping("/{id}")
    public ResponseEntity<AdminUser> getUser(@PathVariable Long id) {
        log.info("Fetching user id={}", id);
        return Optional.ofNullable(store.get(id))
                .map(ResponseEntity::ok)
                .orElse(ResponseEntity.notFound().build());
    }

    // -------------------------------------------------------
    // POST /api/v1/admin/users
    // -------------------------------------------------------
    @PostMapping
    public ResponseEntity<AdminUser> createUser(@Valid @RequestBody AdminUser user) {
        long id = sequence.getAndIncrement();
        user.setId(id);
        user.setActive(true);
        store.put(id, user);
        log.info("Created user id={} email={}", id, user.getEmail());
        return ResponseEntity.status(HttpStatus.CREATED).body(user);
    }

    // -------------------------------------------------------
    // PUT /api/v1/admin/users/{id}
    // -------------------------------------------------------
    @PutMapping("/{id}")
    public ResponseEntity<AdminUser> updateUser(
            @PathVariable Long id,
            @Valid @RequestBody AdminUser updated) {

        if (!store.containsKey(id)) {
            return ResponseEntity.notFound().build();
        }
        updated.setId(id);
        store.put(id, updated);
        log.info("Updated user id={}", id);
        return ResponseEntity.ok(updated);
    }

    // -------------------------------------------------------
    // DELETE /api/v1/admin/users/{id}  (soft delete — deactivate)
    // -------------------------------------------------------
    @DeleteMapping("/{id}")
    public ResponseEntity<Void> deactivateUser(@PathVariable Long id) {
        AdminUser user = store.get(id);
        if (user == null) {
            return ResponseEntity.notFound().build();
        }
        user.setActive(false);
        store.put(id, user);
        log.info("Deactivated user id={}", id);
        return ResponseEntity.noContent().build();
    }

    // -------------------------------------------------------
    // GET /api/v1/admin/users/health
    // Called by the AI pipeline script to confirm the service
    // is healthy before promoting dev → UAT
    // -------------------------------------------------------
    @GetMapping("/health")
    public ResponseEntity<Map<String, Object>> health() {
        return ResponseEntity.ok(Map.of(
                "status", "UP",
                "service", "admin-hub-poc",
                "userCount", store.size(),
                "profile", System.getProperty("spring.profiles.active", "default")
        ));
    }
}
