% 1. Instantiate the compressor class with a quality factor (e.g., 70)
codec = JPEGEncoderDecoder(70);

% 2. Create a dummy 8x8 image block (values 0-255)
originalBlock = uint8(randi([0, 255], 8, 8));

% ----------------------------------------------------
% FORWARD PIPELINE (Encoding)
% ----------------------------------------------------
step1 = codec.levelShiftForward(originalBlock);
step2 = codec.forwardDCT(step1);
step3 = codec.quantize(step2);
step4 = codec.zigzagScan(step3);
step5 = codec.runLengthEncode(step4);
compressedBitstream = codec.huffmanEncode(step5);

% ----------------------------------------------------
% REVERSE PIPELINE (Decoding)
% ----------------------------------------------------
revStep5 = codec.huffmanDecode(compressedBitstream);
revStep4 = codec.runLengthDecode(revStep5);
revStep3 = codec.inverseZigzagScan(revStep4);
revStep2 = codec.dequantize(revStep3);
revStep1 = codec.inverseDCT(revStep2);
reconstructedBlock = codec.levelShiftReverse(revStep1);

% Display results to verify
disp('Original Block:');
disp(originalBlock);
disp('Reconstructed Block (with compression loss):');
disp(reconstructedBlock);