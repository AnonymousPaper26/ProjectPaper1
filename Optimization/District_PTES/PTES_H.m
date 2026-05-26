function H = PTES_H(vol, alpha, H_D)

    beta = 90 - alpha;
    tan_alpha = tand(alpha);
    tan_beta  = tand(beta);

    H = zeros(size(vol));

    for k = 1:numel(vol)
        v = vol(k);

        if v == 0
            H(k) = 0;
        else
            f = @(h) (1/3)*((h/H_D)^2*(h+(h/H_D-2*(h/tan_alpha))/(2*tan_beta)) ...
                - (h/H_D-2*(h/tan_alpha))^2*(h/H_D-2*(h/tan_alpha))/(2*tan_beta)) - v;

            H(k) = fzero(f, 10);  % initial guess = 10
        end
    end
end