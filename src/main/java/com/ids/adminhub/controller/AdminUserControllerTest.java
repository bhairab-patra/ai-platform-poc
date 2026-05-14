package com.ids.adminhub.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.ids.adminhub.model.AdminUser;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;

import static org.hamcrest.Matchers.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@WebMvcTest(AdminUserController.class)
class AdminUserControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    void listUsers_returnsSeedData() throws Exception {
        mockMvc.perform(get("/api/v1/admin/users"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(greaterThanOrEqualTo(2))))
                .andExpect(jsonPath("$[0].name", is("Alice Admin")));
    }

    @Test
    void getUser_existingId_returnsUser() throws Exception {
        mockMvc.perform(get("/api/v1/admin/users/1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email", is("alice@ids.com")));
    }

    @Test
    void getUser_unknownId_returns404() throws Exception {
        mockMvc.perform(get("/api/v1/admin/users/9999"))
                .andExpect(status().isNotFound());
    }

    @Test
    void createUser_validBody_returns201() throws Exception {
        AdminUser newUser = AdminUser.builder()
                .name("Carol Dev")
                .email("carol@ids.com")
                .role("DEVELOPER")
                .build();

        mockMvc.perform(post("/api/v1/admin/users")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(newUser)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id", notNullValue()))
                .andExpect(jsonPath("$.active", is(true)));
    }

    @Test
    void createUser_missingEmail_returns400() throws Exception {
        AdminUser bad = AdminUser.builder().name("No Email").build();

        mockMvc.perform(post("/api/v1/admin/users")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(bad)))
                .andExpect(status().isBadRequest());
    }

    @Test
    void deactivateUser_setsActiveFalse() throws Exception {
        mockMvc.perform(delete("/api/v1/admin/users/2"))
                .andExpect(status().isNoContent());

        mockMvc.perform(get("/api/v1/admin/users/2"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.active", is(false)));
    }

    @Test
    void health_returnsUp() throws Exception {
        mockMvc.perform(get("/api/v1/admin/users/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status", is("UP")));
    }
}
