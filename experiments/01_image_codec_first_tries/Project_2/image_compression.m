classdef image_compression < handle
    methods
        function obj = image_compression()
            % Constructor (Empty)
        end
        
        % ==========================================
        % STREAMLINED FORWARD PIPELINE
        % ==========================================
        function [rle_stream, q_blocks] = fast_forward_pipeline(~, matrix, Q_val)
            [H, W] = size(matrix);
            br = H / 8;
            bc = W / 8;
            
            % 1. Vectorized Level Shift
            shifted = double(matrix) - 128.0;
            
            % 2. Vectorized 8x8 block splitting into 3D pages
            blocks_4d = reshape(shifted, 8, br, 8, bc);
            blocks_3d = reshape(permute(blocks_4d, [1, 3, 2, 4]), 8, 8, br * bc);
            
            % 3. Vectorized 2D DCT across all 3D pages at once
            dct_blocks = dct(dct(blocks_3d, [], 1), [], 2);
            
            % 4. Element-wise division (Works seamlessly for scalar Q or 8x8 Matrix)
            q_blocks = round(dct_blocks ./ Q_val);
            
            % Precompute zigzag indices for 1D mapping
            ind = reshape(1:64, 8, 8)';
            zigzag_indices = [];
            for k = 1:15
                diag_elems = diag(fliplr(ind), k-8);
                if mod(k, 2) == 0, diag_elems = flipud(diag_elems); end
                zigzag_indices = [zigzag_indices; diag_elems];
            end
            
            % 5. Fast Global Zigzag Scan combining all blocks into a 1D sequence
            total_blocks = br * bc;
            all_zigzag = zeros(1, 64 * total_blocks);
            
            for idx = 1:total_blocks
                blk = q_blocks(:, :, idx)';
                all_zigzag((idx-1)*64 + 1 : idx*64) = blk(zigzag_indices);
            end
            
            % 6. Run-length encode the entire channel-wide stream at once
            d = [true, diff(all_zigzag) ~= 0];
            counts = diff([find(d), numel(all_zigzag) + 1]);
            values = all_zigzag(d);
            rle_stream = zeros(1, 2 * numel(values));
            rle_stream(1:2:end) = counts;
            rle_stream(2:2:end) = values;
        end
        
        % Global Channel-wide Huffman Encoder
        function [huffman_bits, dict] = global_huffman_encode(~, rle_stream)
            unique_symbols = unique(rle_stream);
            if numel(unique_symbols) <= 1
                dict = {unique_symbols, 0};
                huffman_bits = zeros(1, numel(rle_stream));
                return;
            end
            counts_h = histcounts(rle_stream, [unique_symbols, max(unique_symbols)+1]);
            probs = counts_h / sum(counts_h);
            dict = huffmandict(unique_symbols, probs);
            huffman_bits = huffmanenco(rle_stream, dict);
        end
        
        % ==========================================
        % STREAMLINED REVERSE PIPELINE
        % ==========================================
        function rle_stream = global_huffman_decode(~, huffman_bits, dict)
            if size(dict, 1) == 1
                rle_stream = repmat(dict{1,1}, 1, numel(huffman_bits));
            else
                rle_stream = huffmandeco(huffman_bits, dict);
            end
        end
        
        function recon_matrix = fast_reverse_pipeline(~, rle_stream, Q_val, br, bc)
            total_blocks = br * bc;
            
            % 1. Global Run-length decode
            counts = rle_stream(1:2:end);
            values = rle_stream(2:2:end);
            all_zigzag = zeros(1, sum(counts));
            idx_ptr = 1;
            for i = 1:numel(counts)
                all_zigzag(idx_ptr : idx_ptr + counts(i) - 1) = values(i);
                idx_ptr = idx_ptr + counts(i);
            end
            
            % Precompute inverse zigzag index map
            ind = reshape(1:64, 8, 8)';
            zigzag_indices = [];
            for k = 1:15
                diag_elems = diag(fliplr(ind), k-8);
                if mod(k, 2) == 0, diag_elems = flipud(diag_elems); end
                zigzag_indices = [zigzag_indices; diag_elems];
            end
            [~, inverse_indices] = sort(zigzag_indices);
            
            % 2. Inverse Zigzag Scan back into 3D structure
            q_blocks = zeros(8, 8, total_blocks);
            for idx = 1:total_blocks
                t_block = zeros(8, 8);
                t_block(inverse_indices) = all_zigzag((idx-1)*64 + 1 : idx*64);
                q_blocks(:, :, idx) = t_block';
            end
            
            % 3. Vectorized Dequantization using scalar or matrix
            dct_blocks = q_blocks .* Q_val;
            
            % 4. Vectorized 2D Inverse DCT
            shifted_blocks = idct(idct(dct_blocks, [], 1), [], 2);
            
            % 5. 3D-to-2D Matrix Reconstitution
            recon_4d = reshape(shifted_blocks, 8, 8, br, bc);
            recon_permuted = permute(recon_4d, [1, 3, 2, 4]);
            shifted_matrix = reshape(recon_permuted, br * 8, bc * 8);
            
            % 6. Reverse level shift and clip
            recon = shifted_matrix + 128.0;
            recon(recon < 0) = 0;
            recon(recon > 255) = 255;
            recon_matrix = uint8(recon);
        end
    end
end