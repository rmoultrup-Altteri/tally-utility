INSERT INTO public.tenants (id, name, slug) VALUES ('00000000-0000-4000-8000-0000000026f0', 'Race26', 'race26');
INSERT INTO public.users (id, tenant_id, display_name, email, role) VALUES ('00000000-0000-4000-8000-0000000026f1', '00000000-0000-4000-8000-0000000026f0', 'Op', 'op@race26.test', 'operator');
INSERT INTO public.customers (id, tenant_id, customer_number, customer_type) VALUES ('00000000-0000-4000-8000-0000000026f2', '00000000-0000-4000-8000-0000000026f0', 'R26-C', 'residential');
INSERT INTO public.service_locations (id, tenant_id, customer_id, location_number, address_line1, city, state, zip) VALUES ('00000000-0000-4000-8000-0000000026f3', '00000000-0000-4000-8000-0000000026f0', '00000000-0000-4000-8000-0000000026f2', 'L', '1 Main', 'Brenham', 'TX', '77833');
