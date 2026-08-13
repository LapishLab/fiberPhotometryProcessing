from __future__ import annotations

from datetime import datetime
from pathlib import Path
from shutil import copy2
import json
import logging
import pickle
import sys

import pandas as pd
from scipy.io import savemat

from parsing import (
    get_datetime_from_parsed_med,
    parse_all_files_in_folder,
)


# Maximum allowed difference between the session-folder timestamp
# and the MED file timestamp.
MAX_TIME_DIFFERENCE_MINUTES = 40

# Change to True only when you intentionally want to regenerate
# existing med.mat, med.json, and med.pkl files.
OVERWRITE_EXISTING = False


def batch_process_med(
    base_dir: str | Path,
    overwrite_existing: bool = False,
) -> None:
    """
    Parse MED data for all date-named session folders in base_dir.

    Sessions that already contain a parsed med.mat file are skipped
    unless overwrite_existing is True.
    """
    base_dir = Path(base_dir)

    if not base_dir.is_dir():
        raise NotADirectoryError(
            f"MAVRS data folder does not exist:\n{base_dir}"
        )

    session_dirs = sorted(
        folder
        for folder in base_dir.iterdir()
        if folder.is_dir()
        and len(folder.name) >= 19
        and folder.name[:4].isdigit()
    )

    if not session_dirs:
        logging.warning(
            "No date-named session folders were found inside:\n%s",
            base_dir,
        )
        return

    processed = 0
    skipped = 0
    failed = 0

    for index, session_dir in enumerate(session_dirs, start=1):
        print("\n" + "=" * 70)
        print(
            f"Processing {index} of {len(session_dirs)}: "
            f"{session_dir.name}"
        )
        print("=" * 70)

        try:
            result = process_session(
                session_dir,
                overwrite_existing=overwrite_existing,
            )

            if result == "processed":
                processed += 1
            elif result == "skipped":
                skipped += 1
            else:
                failed += 1

        except Exception:
            failed += 1
            logging.exception(
                "Unexpected error while processing:\n%s",
                session_dir,
            )

    print("\n" + "=" * 70)
    print("MED processing complete")
    print(f"Processed: {processed}")
    print(f"Skipped:   {skipped}")
    print(f"Failed:    {failed}")
    print("=" * 70)


def process_session(
    dir_path: str | Path,
    overwrite_existing: bool = False,
) -> str:
    """
    Parse the MED file associated with one recording session.

    The selected MED file is saved inside:

        pi-data_.../fiber.../med/

    Outputs:
        med.mat
        med.json
        med.pkl
        original MED text file

    Returns:
        "processed", "skipped", or "failed"
    """
    dir_path = Path(dir_path)

    # Locate the pi-data folder first so that the expected output path
    # can be checked before parsing the raw MED file.
    pi_folder = find_subfolder(dir_path, pattern="pi_data")

    if pi_folder is None:
        logging.warning(
            "No pi-data folder found for:\n%s",
            dir_path,
        )
        return "failed"

    # Locate fiber01 or equivalent.
    fiber_folders = [
        path
        for path in pi_folder.iterdir()
        if path.is_dir()
        and path.name.lower().startswith("fiber")
    ]

    if len(fiber_folders) != 1:
        logging.warning(
            "Expected exactly one fiber folder inside:\n%s\nFound: %s",
            pi_folder,
            [path.name for path in fiber_folders],
        )
        return "failed"

    fiber_folder = fiber_folders[0]
    med_out_folder = fiber_folder / "med"
    med_mat_file = med_out_folder / "med.mat"

    # Skip sessions that were already processed.
    if med_mat_file.is_file() and not overwrite_existing:
        print(f"Parsed MED data already exists. Skipping:\n{med_mat_file}")
        return "skipped"

    # Locate the med_pc folder containing raw MED files.
    medpc_folder = find_subfolder(dir_path, pattern="med_pc")

    if medpc_folder is None:
        logging.warning(
            "No med_pc folder found for:\n%s",
            dir_path,
        )
        return "failed"

    # Parse all raw MED files found inside the med_pc folder.
    try:
        paths, parsed = parse_all_files_in_folder(medpc_folder)
    except Exception as error:
        logging.warning(
            "Could not parse MED files inside:\n%s\nError: %s",
            medpc_folder,
            error,
        )
        return "failed"

    if not paths:
        logging.warning(
            "med_pc folder contains no usable MED files:\n%s",
            medpc_folder,
        )
        return "failed"

    if len(paths) != len(parsed):
        logging.warning(
            "Parser returned different numbers of paths and parsed files "
            "for:\n%s",
            dir_path,
        )
        return "failed"

    med_table = pd.DataFrame(
        {
            "path": [Path(path) for path in paths],
            "parsed": parsed,
        }
    )

    # Extract the recording start time from the session folder name.
    try:
        session_time = get_session_time(dir_path)
    except ValueError as error:
        logging.warning(
            "Could not read session timestamp from folder:\n%s\nError: %s",
            dir_path,
            error,
        )
        return "failed"

    # Extract the timestamp stored in each parsed MED file.
    try:
        med_table["datetime"] = med_table["parsed"].apply(
            get_datetime_from_parsed_med
        )
    except Exception as error:
        logging.warning(
            "Could not extract MED timestamps for:\n%s\nError: %s",
            dir_path,
            error,
        )
        return "failed"

    # Calculate signed and absolute time differences.
    med_table["time_difference_minutes"] = (
        session_time - med_table["datetime"]
    ) / pd.Timedelta(minutes=1)

    med_table["absolute_difference_minutes"] = (
        med_table["time_difference_minutes"].abs()
    )

    # Select valid MED files
    # Normally, only MED files within 40 minutes of the fiber
    # session are considered
    # Known exception: 2026-07-15_15-09-51_fiberTAC_rat42

    session_name = dir_path.name

    special_session_name = (
        "2026-07-15_15-09-51_fiberTAC_rat42"
    )

    special_med_name = (
        "!2026-07-15_16h26m.Subject 42"
    )

    if session_name == special_session_name:

        print(
            "\nKnown MED-file exception detected for "
            f"{session_name}."
        )

        # Search specifically for the manually confirmed MED file.
        special_match_mask = med_table["path"].apply(
            lambda path: special_med_name in Path(path).name
        )

        valid_med_table = med_table.loc[
            special_match_mask
        ].copy()

        if valid_med_table.empty:

            logging.warning(
                "Confirmed MED file was not found for this session.\n"
                "Session: %s\n"
                "Expected MED file: %s\n"
                "MED files checked:\n%s",
                dir_path,
                special_med_name,
                "\n".join(
                    f"  {row.path.name}: "
                    f"{row.absolute_difference_minutes:.2f} min"
                    for row in med_table.itertuples()
                ),
            )

            return "failed"

        print(
            "Using manually confirmed MED file: "
            f"{valid_med_table.iloc[0]['path'].name}"
        )

        print(
            "Time difference: "
            f"{valid_med_table.iloc[0]['absolute_difference_minutes']:.2f} "
            "minutes"
        )

    else:

        # Standard MED matching rule for all other sessions.
        valid_med_table = med_table.loc[
            med_table["absolute_difference_minutes"]
            < MAX_TIME_DIFFERENCE_MINUTES
        ].copy()

        if valid_med_table.empty:

            logging.warning(
                "No MED file occurred within %d minutes of the session.\n"
                "Session: %s\n"
                "MED files checked:\n%s",
                MAX_TIME_DIFFERENCE_MINUTES,
                dir_path,
                "\n".join(
                    f"  {row.path.name}: "
                    f"{row.absolute_difference_minutes:.2f} min"
                    for row in med_table.itertuples()
                ),
            )

            return "failed"

    # Select the MED file closest in time to the recording session.
    closest_index = valid_med_table[
        "absolute_difference_minutes"
    ].idxmin()

    selected_row = valid_med_table.loc[closest_index]
    selected_path = Path(selected_row["path"])
    selected_parsed = selected_row["parsed"]
    selected_difference = float(
        selected_row["absolute_difference_minutes"]
    )

    if len(valid_med_table) > 1:
        print(
            f"Found {len(valid_med_table)} MED files within "
            f"{MAX_TIME_DIFFERENCE_MINUTES} minutes."
        )
        print(
            "Using the closest file: "
            f"{selected_path.name} "
            f"({selected_difference:.2f} minutes from session time)"
        )
    else:
        print(
            f"Matched MED file: {selected_path.name} "
            f"({selected_difference:.2f} minutes from session time)"
        )

    # Create output directory only after a valid MED file is found.
    med_out_folder.mkdir(parents=True, exist_ok=True)

    try:
        # Copy the selected original MED file.
        copied_med_path = med_out_folder / selected_path.name

        # copy2 overwrites a file with the same name when requested.
        copy2(selected_path, copied_med_path)

        # Convert field names into MATLAB-compatible names.
        mat_parsed = make_mat_safe_dict(selected_parsed.copy())

        # Save MATLAB file.
        savemat(
            med_out_folder / "med.mat",
            mat_parsed,
            long_field_names=True,
        )

        # Save JSON.
        with open(
            med_out_folder / "med.json",
            "w",
            encoding="utf-8",
        ) as file:
            json.dump(
                selected_parsed,
                file,
                indent=4,
                default=json_serialization_fallback,
            )

        # Save pickle.
        with open(
            med_out_folder / "med.pkl",
            "wb",
        ) as file:
            pickle.dump(selected_parsed, file)

    except Exception as error:
        logging.warning(
            "Could not save parsed MED outputs for:\n%s\nError: %s",
            dir_path,
            error,
        )
        return "failed"

    print(f"Saved parsed MED data to:\n{med_out_folder}")
    return "processed"


def find_subfolder(
    dir_path: str | Path,
    pattern: str,
) -> Path | None:
    """
    Recursively find exactly one directory whose normalized name starts
    with pattern.

    Hyphens and underscores are treated as equivalent.
    """
    dir_path = Path(dir_path)

    normalized_pattern = (
        pattern.lower()
        .replace("-", "_")
    )

    matches = [
        path
        for path in dir_path.rglob("*")
        if path.is_dir()
        and path.name.lower().replace("-", "_").startswith(
            normalized_pattern
        )
    ]

    if len(matches) == 1:
        return matches[0]

    print(f"\nSearching for folder pattern: {pattern}")
    print(f"Inside: {dir_path}")
    print(f"Number of matches: {len(matches)}")

    for match in matches:
        print(f"  {match}")

    return None


def get_session_time(session_path: str | Path) -> datetime:
    """
    Extract a datetime from the first 19 characters of a session folder.

    Expected format:
        YYYY-MM-DD_HH-MM-SS
    """
    session_path = Path(session_path)
    date_string = session_path.name[:19]

    return datetime.strptime(
        date_string,
        "%Y-%m-%d_%H-%M-%S",
    )


def make_mat_safe_dict(data: dict) -> dict:
    """
    Return a copy of a dictionary with MATLAB-compatible field names.
    """
    matlab_keywords = {
        "break",
        "case",
        "catch",
        "classdef",
        "continue",
        "else",
        "elseif",
        "end",
        "for",
        "function",
        "global",
        "if",
        "otherwise",
        "parfor",
        "persistent",
        "return",
        "spmd",
        "switch",
        "try",
        "while",
    }

    safe_data = {}

    for original_key, value in data.items():
        key = str(original_key).replace(" ", "_")

        # MATLAB structure field names are limited to 63 characters.
        key = key[:63]

        if not key:
            key = "var_empty"

        if key in matlab_keywords or not key[0].isalpha():
            key = f"var_{key}"

        # Replace other unsupported characters with underscores.
        key = "".join(
            character
            if character.isalnum() or character == "_"
            else "_"
            for character in key
        )

        # Avoid silently replacing a previous field with the same
        # normalized name.
        original_safe_key = key
        suffix = 1

        while key in safe_data:
            suffix_text = f"_{suffix}"
            key = (
                original_safe_key[: 63 - len(suffix_text)]
                + suffix_text
            )
            suffix += 1

        safe_data[key] = value

    return safe_data


def json_serialization_fallback(value):
    """
    Convert common non-JSON-native values into serializable objects.
    """
    if isinstance(value, Path):
        return str(value)

    if isinstance(value, datetime):
        return value.isoformat()

    if hasattr(value, "tolist"):
        return value.tolist()

    if hasattr(value, "item"):
        return value.item()

    return str(value)


if __name__ == "__main__":
    logging.basicConfig(
        level=logging.INFO,
        format="%(levelname)s: %(message)s",
    )

    if len(sys.argv) != 2:
        raise ValueError(
            "Provide the MAVRS_data folder as the first argument.\n"
            "Example:\n"
            'python med_processing.py "C:\\path\\to\\MAVRS_data"'
        )

    batch_process_med(
        sys.argv[1],
        overwrite_existing=OVERWRITE_EXISTING,
    )