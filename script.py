import argparse
import numpy as np
import matplotlib.pyplot as plt

# --- CONFIGURATION MATCHING YOUR VERILOG ---
W_IN, H_IN = 640, 480
W_OUT, H_OUT = 1920, 1080
CHANNELS = 3  # 1 for Grayscale, 3 for RGB

def generate_test_image(filename="input.hex"):
    """Generates a synthetic test pattern (Gradient + Circle)."""
    print(f"Generating {W_IN}x{H_IN} image with {CHANNELS} channels...")
    
    img = np.zeros((H_IN, W_IN, CHANNELS), dtype=np.uint8)

    for y in range(H_IN):
        for x in range(W_IN):
            # 1. Background Gradient
            val = int((x / W_IN) * 255)
            
            if CHANNELS == 1:
                img[y, x, 0] = val
            else:
                img[y, x, 0] = val              # R = Gradient
                img[y, x, 1] = 255 - val        # G = Inverse Gradient
                img[y, x, 2] = int((y/H_IN)*255) # B = Vertical Gradient

            # 2. Draw a white circle in the center
            cx, cy = W_IN // 2, H_IN // 2
            if (x - cx)**2 + (y - cy)**2 < (W_IN // 4)**2:
                img[y, x, :] = 255

    # Save as HEX file for Verilog $readmemh
    with open(filename, 'w') as f:
        # Flatten the array: Row-by-row, then pixel-by-pixel, then channel-by-channel
        flat_data = img.flatten()
        for byte in flat_data:
            f.write(f"{byte:02X}\n") # Write as 2-digit hex per line
            
    print(f"Saved to {filename}. Total bytes: {len(flat_data)}")
    
    # Show original
    plt.imshow(img.squeeze(), cmap='gray' if CHANNELS==1 else None)
    plt.title("Original Input Image")
    plt.show()

def view_output_image(filename="output.hex"):
    """Reads the hex file from Verilog and displays it."""
    print(f"Reading {filename}...")
    
    try:
        with open(filename, 'r') as f:
            lines = f.readlines()
            
        data = []
        for line in lines:
            # 1. Remove whitespace
            line = line.strip()
            
            # 2. Skip empty lines or full comment lines
            if not line or line.startswith("//") or line.startswith("@"):
                continue
            
            # 3. Remove inline comments (e.g., "FF // data")
            clean_line = line.split("//")[0].strip()
            
            # 4. Parse hex values (handles "FF" or "FF AA 00" on one line)
            tokens = clean_line.split()
            for token in tokens:
                try:
                    data.append(int(token, 16))
                except ValueError:
                    print(f"Warning: Skipping invalid token '{token}'")
                    continue

        data = np.array(data, dtype=np.uint8)
        
        # Check size
        expected_size = W_OUT * H_OUT * CHANNELS
        if len(data) != expected_size:
            print(f"Error: Expected {expected_size} bytes, got {len(data)}.")
            print("Tip: Check if your Verilog simulation finished correctly.")
            return

        # Reshape to image dimensions
        img = data.reshape((H_OUT, W_OUT, CHANNELS))
        
        plt.imshow(img.squeeze(), cmap='gray' if CHANNELS==1 else None)
        plt.title(f"Scaled Output ({W_OUT}x{H_OUT})")
        plt.show()
        
    except FileNotFoundError:
        print("Error: output.hex not found. Run simulation first.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--generate", action="store_true", help="Create input.hex")
    parser.add_argument("--view", action="store_true", help="View output.hex")
    args = parser.parse_args()

    if args.generate:
        generate_test_image()
    elif args.view:
        view_output_image()
    else:
        print("Use --generate to create input, or --view to see output.")