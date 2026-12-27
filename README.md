# 🏥 Tata 1mg SQL Business Analysis (PostgreSQL)

> Business-driven SQL queries solving real-world healthcare & e-commerce analytics problems on a simulated Tata 1mg dataset.

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-15+-blue?style=flat-square&logo=postgresql)
![Domain](https://img.shields.io/badge/Domain-Healthcare%20%7C%20E--commerce-green?style=flat-square)
![Status](https://img.shields.io/badge/Status-Completed-success?style=flat-square)

---

## 📌 Project Overview

This project analyzes a simulated Tata 1mg database covering:

- 🛒 Medicine orders & order items
- 🚚 Delivery performance (Express vs Standard)
- 🧪 Lab test bookings & phlebotomist collections
- 👨‍⚕️ Online consultations
- 💊 Generic substitutions (branded → generic)
- 📍 City-wise & regional performance

The goal is to demonstrate advanced SQL skills — CTEs, window functions, `FILTER`, `LAG`, `DENSE_RANK`, `generate_series`, and more.

---

## 🗂️ Repository Structure

```text
tata1mg-sql-analysis/
│
├── Data/                   # CSV / raw data files (if any)
├── Postgresql/             # PostgreSQL schema + queries
│   ├── tata1mg_db.sql          # Database schema & data
│   └── Business_review.sql # Business analysis queries
└── README.md               # Project documentation
