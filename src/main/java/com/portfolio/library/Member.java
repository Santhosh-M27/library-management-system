package com.portfolio.library;

import java.time.LocalDate;

public record Member(long id, String name, String email, String phone,
                     LocalDate registered, Status status) {
    public enum Status { ACTIVE, INACTIVE }
}
