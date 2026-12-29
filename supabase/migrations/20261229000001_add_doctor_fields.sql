-- Add speciality and hospital columns to profiles table for dermatologists
ALTER TABLE public.profiles
ADD COLUMN speciality text CHECK (speciality IS NULL OR char_length(speciality) <= 120),
ADD COLUMN hospital text CHECK (hospital IS NULL OR char_length(hospital) <= 200);

-- Create index for faster dermatologist queries
CREATE INDEX profiles_dermatologist_active_idx ON public.profiles (role, status)
WHERE role = 'dermatologist' AND status = 'Active';

-- Create RPC function to list available dermatologists (safe, no PII exposure)
CREATE OR REPLACE FUNCTION public.list_available_dermatologists()
RETURNS TABLE (
  id uuid,
  full_name text,
  speciality text,
  hospital text,
  pending_cases_count bigint
) SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
BEGIN
  RETURN QUERY
  SELECT
    p.id,
    p.full_name,
    p.speciality,
    p.hospital,
    COUNT(s.id) FILTER (WHERE s.status IN ('Pending Review', 'Review Required') AND s.assigned_doctor_id = p.id) as pending_cases_count
  FROM profiles p
  LEFT JOIN scans s ON s.assigned_doctor_id = p.id
  WHERE p.role = 'dermatologist' AND p.status = 'Active'
  GROUP BY p.id, p.full_name, p.speciality, p.hospital
  ORDER BY pending_cases_count ASC, p.full_name ASC;
END;
$$;

GRANT EXECUTE ON FUNCTION public.list_available_dermatologists() TO authenticated;

-- Create RPC function to assign a scan to a chosen dermatologist
CREATE OR REPLACE FUNCTION public.assign_scan_to_doctor(
  _scan_id uuid,
  _doctor_id uuid
) RETURNS void SECURITY DEFINER
SET search_path = public
LANGUAGE plpgsql AS $$
BEGIN
  UPDATE scans
  SET
    assigned_doctor_id = _doctor_id,
    assigned_at = extract(epoch from now()) * 1000,
    status = 'Pending Review'
  WHERE id = _scan_id;
END;
$$;

GRANT EXECUTE ON FUNCTION public.assign_scan_to_doctor(uuid, uuid) TO service_role;

